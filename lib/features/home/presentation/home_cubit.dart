import 'home_metadata_loader.dart';
import 'home_tournaments_loader.dart';
import 'home_location_tracker.dart';
import 'home_city_matcher.dart';
import 'dart:convert';
import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/cache/caching_key.dart';
import '../../../core/cache/preference_manager.dart';
import '../../../core/di.dart';
import '../../../core/models/geo_coordinates.dart';
import '../../../core/services/location_service.dart';
import '../../tournaments/domain/usecases/get_tournaments_usecase.dart';
import '../../tournaments/domain/usecases/get_home_tournament_usecase.dart';
import '../../tournaments/domain/usecases/get_my_active_tournament_usecase.dart';
import '../domain/repositories/home_repository.dart';
import '../domain/usecases/discover_lounges_usecase.dart';
import '../domain/usecases/recalculate_lounge_distances_usecase.dart';
import 'home_state.dart';
import '../data/models/lounge_model.dart';
import '../data/models/home_params.dart';

class HomeCubit extends Cubit<HomeState> {
  static const double _manualCityResetDistanceKm = 25.0;

  final HomeRepository _homeRepository;
  final DiscoverLoungesUseCase _discover;
  final RecalculateLoungeDistancesUseCase _recalculate;
  final LocationService _locationService;
  final PreferenceManager _pref;
  late final HomeMetadataLoader _metadata = HomeMetadataLoader(
    _homeRepository,
    _pref,
    () => state,
    _safeEmit,
  );
  late final HomeTournamentsLoader _tournaments;
  late final HomeLocationTracker _location = HomeLocationTracker(_pref);
  final Stream<Position> Function() _positions;
  StreamSubscription<Position>? _positionSubscription;
  int _homeDataFetchToken = 0;
  int _locationReadToken = 0;
  bool _manualCitySelection = false;
  GeoCoordinates? _manualCityCoordinates;
  GeoCoordinates? _serverLoadedCoordinates;

  HomeCubit(
    this._homeRepository,
    this._locationService,
    GetTournamentsUseCase tournaments,
    GetHomeTournamentUseCase homeTournament,
    GetMyActiveTournamentUseCase activeTournament, {
    PreferenceManager? preferenceManager,
    DiscoverLoungesUseCase? discover,
    RecalculateLoungeDistancesUseCase recalculate =
        const RecalculateLoungeDistancesUseCase(),
    Stream<Position> Function()? positions,
  }) : _pref = preferenceManager ?? sl<PreferenceManager>(),
       _discover = discover ?? DiscoverLoungesUseCase(_homeRepository),
       _recalculate = recalculate,
       _positions = positions ?? HomeLocationTracker.platformPositions,
       super(const HomeState()) {
    _tournaments = HomeTournamentsLoader(
      tournaments,
      homeTournament,
      activeTournament,
      _pref,
      () => state,
      _safeEmit,
    );
  }

  void _safeEmit(HomeState s) {
    if (!isClosed) emit(s);
  }

  Future<void> init() async {
    if (isClosed) return;
    _metadata.loadCached();
    _applyDistanceEstimates();
    final cached = state.nearestLounges.isNotEmpty;
    final hasCoords = _location.coordinates != null;
    _safeEmit(
      state.copyWith(
        status: cached ? HomeStatus.success : HomeStatus.loading,
        isLoungesLoading: !cached,
        isPromosLoading: state.promotions.isEmpty,
        isCategoriesLoading: state.categories.isEmpty,
        hasLocation: hasCoords,
      ),
    );
    final cities = _metadata.loadCities();
    unawaited(_metadata.loadPromotions());
    unawaited(_metadata.loadCategories());
    unawaited(_metadata.loadPoints(_pref.userId()));
    unawaited(_tournaments.load());
    if (!cached) unawaited(getHomeData());
    await _detectLocation(cities);
  }

  Future<void> refreshHome() async {
    _safeEmit(state.copyWith(status: HomeStatus.refreshing));
    await Future.wait([
      _metadata.loadCities(),
      _metadata.loadPromotions(),
      _metadata.loadCategories(),
      _metadata.loadPoints(_pref.userId()),
      _tournaments.load(),
      getHomeData(forceLoading: false),
    ]);
  }

  Future<void> getHomeData({
    bool isLoadMore = false,
    bool forceLoading = false,
  }) async {
    if (isClosed) return;
    if (isLoadMore &&
        (state.hasReachedMax || state.status == HomeStatus.loadingMore)) {
      return;
    }
    final coordinates = _location.coordinates;
    // L-09: Only recompute local haversine distances for cached/offline data or
    // when coordinates changed since the last authoritative server fetch.
    if (_serverLoadedCoordinates == null ||
        _serverLoadedCoordinates != coordinates) {
      _applyDistanceEstimates();
    }
    final token = ++_homeDataFetchToken;
    _location.lastRequested = coordinates;
    final nextPage = isLoadMore ? state.currentPage + 1 : 0;
    final background =
        state.nearestLounges.isNotEmpty &&
        !isLoadMore &&
        !forceLoading &&
        !state.isLoungesLoading;
    _prepareLoungesRequest(
      isLoadMore,
      background,
      nextPage,
      coordinates != null,
    );

    // L-05: When coordinates are unavailable, do not request 'nearest' and
    // pretend distance sorting happened — send 'top_rated'.
    final effectiveSortType =
        (coordinates == null || state.sortType == LoungeSortType.topRated)
        ? 'top_rated'
        : 'nearest';

    // L-02: Apply search radius only when coordinates are present and no
    // explicit city filter overrides the area.
    final effectiveRadiusKm =
        (coordinates != null &&
            (state.selectedCity == null || state.selectedCity!.isEmpty))
        ? state.searchRadiusKm
        : null;

    final result = await _discover(
      GetLoungesParams(
        lat: coordinates?.latitude,
        lng: coordinates?.longitude,
        city: state.selectedCity,
        categoryIds: state.selectedCategoryIds,
        sortType: effectiveSortType,
        limit: 10,
        offset: nextPage * 10,
        radiusKm: effectiveRadiusKm,
      ),
    );
    if (token != _homeDataFetchToken || isClosed) return;
    result.fold(
      (f) => _safeEmit(
        state.copyWith(
          status: HomeStatus.failure,
          isLoungesLoading: false,
          errorMessage: f.message,
        ),
      ),
      (lounges) => _applyLounges(lounges, isLoadMore, coordinates),
    );
  }

  void _prepareLoungesRequest(
    bool isLoadMore,
    bool background,
    int nextPage,
    bool hasCoords,
  ) {
    _safeEmit(
      state.copyWith(
        status: isLoadMore
            ? HomeStatus.loadingMore
            : background
            ? HomeStatus.refreshing
            : HomeStatus.loading,
        isLoungesLoading: !isLoadMore && !background,
        currentPage: nextPage,
        hasReachedMax: isLoadMore ? state.hasReachedMax : false,
        hasLocation: hasCoords,
      ),
    );
  }

  void _applyLounges(
    List<LoungeModel> lounges,
    bool isLoadMore,
    GeoCoordinates? fetchedCoordinates,
  ) {
    _serverLoadedCoordinates = fetchedCoordinates;
    final updated = isLoadMore
        ? [...state.nearestLounges, ...lounges]
        : lounges;
    _safeEmit(
      state.copyWith(
        status: HomeStatus.success,
        isLoungesLoading: false,
        nearestLounges: updated,
        hasReachedMax: lounges.length < 10,
        hasLocation: fetchedCoordinates != null,
      ),
    );
    if (!isLoadMore) {
      _pref.saveValue(
        CachingKey.cachedLounges,
        jsonEncode(updated.map((e) => e.toJson()).toList()),
      );
    }
  }

  void _applyDistanceEstimates() {
    if (state.nearestLounges.isEmpty) return;
    final lounges = _recalculate(
      state.nearestLounges,
      _location.coordinates,
      sortByDistance: state.sortType == LoungeSortType.nearest,
    );
    final next = state.copyWith(nearestLounges: lounges);
    if (next == state) return;
    _safeEmit(next);
    _pref.saveValue(
      CachingKey.cachedLounges,
      jsonEncode(lounges.map((lounge) => lounge.toJson()).toList()),
    );
  }

  void changeSortType(LoungeSortType type) {
    if (type == LoungeSortType.nearest && _location.coordinates == null) {
      return;
    }
    if (state.sortType == type) return;
    _safeEmit(state.copyWith(sortType: type, isLoungesLoading: true));
    getHomeData();
  }

  void changeLayoutMode(LoungeLayoutMode mode) {
    if (state.layoutMode == mode) return;
    _safeEmit(state.copyWith(layoutMode: mode));
  }

  void loadMore() => getHomeData(isLoadMore: true);

  /// L-02: Widens the nearby search radius (100 km -> 500 km -> unlimited).
  Future<void> widenSearchRadius() async {
    final current = state.searchRadiusKm;
    if (current == null) {
      await getHomeData(forceLoading: true);
      return;
    }
    if (current < 500) {
      _safeEmit(state.copyWith(searchRadiusKm: 500.0, isLoungesLoading: true));
    } else {
      _safeEmit(
        state.copyWith(clearSearchRadius: true, isLoungesLoading: true),
      );
    }
    await getHomeData(forceLoading: true);
  }

  /// L-06: Lets the user recover from denied / disabled location right from the app.
  Future<void> openLocationSettings() async {
    switch (state.locationStatus) {
      case LocationFixStatus.permissionDeniedForever:
        await _locationService.openAppSettings();
        break;
      case LocationFixStatus.serviceDisabled:
        await _locationService.openLocationSettings();
        break;
      default:
        await _detectLocation(
          state.availableCities.isEmpty
              ? _metadata.loadCities()
              : Future.value(state.availableCities),
        );
        break;
    }
  }

  void _maybeResetManualCityOnTravel(GeoCoordinates current) {
    if (!_manualCitySelection || _manualCityCoordinates == null) return;
    final movedKm = _manualCityCoordinates!.distanceInKilometersTo(current);
    if (movedKm > _manualCityResetDistanceKm) {
      _manualCitySelection = false;
      _manualCityCoordinates = null;
      _safeEmit(state.copyWith(isManualCitySelection: false));
    }
  }

  Future<void> _detectLocation(
    Future<List<Map<String, dynamic>>> citiesFuture,
  ) async {
    final token = ++_locationReadToken;
    final fix = await _locationService.getCurrentLocationWithStatus();
    if (isClosed || token != _locationReadToken) return;
    final pos = fix.position;
    if (pos == null) {
      // L-01 & L-06: Keep last address on screen marked as possibly outdated,
      // and surface the permission/service status so the user can recover.
      _safeEmit(
        state.copyWith(
          locationStatus: fix.status,
          hasLocation: _location.coordinates != null,
          isAddressOutdated:
              (state.currentAddress?.trim().isNotEmpty ?? false) ||
              _pref.getValue(CachingKey.currentAddress).trim().isNotEmpty,
        ),
      );
      return;
    }

    final moved = _location.hasMoved(pos);
    if (!await _location.save(pos) || isClosed || token != _locationReadToken) {
      return;
    }
    final nextCoords = GeoCoordinates.fromPair(pos.latitude, pos.longitude);
    if (nextCoords != null) {
      _maybeResetManualCityOnTravel(nextCoords);
    }
    _safeEmit(
      state.copyWith(
        locationStatus: LocationFixStatus.ok,
        hasLocation: true,
        isAddressOutdated: false,
      ),
    );
    final address = await _locationService.getAddressFromLatLng(
      pos.latitude,
      pos.longitude,
    );
    final cities = await citiesFuture;
    if (isClosed || token != _locationReadToken) return;
    final cityChanged = _updateDetectedCity(address, cities);
    if (address != null) {
      await _pref.saveValue(CachingKey.currentAddress, address);
      if (isClosed || token != _locationReadToken) return;
      _safeEmit(
        state.copyWith(currentAddress: address, isAddressOutdated: false),
      );
    }
    if (moved || cityChanged) unawaited(getHomeData());
  }

  Future<void> fetchTournamentsData() => _tournaments.load();

  void startLocationListening() {
    if (isClosed || _positionSubscription != null) return;
    _positionSubscription = _positions().listen(
      _onPosition,
      onError: (Object error) {
        stopLocationListening();
      },
    );
  }

  Future<void> _onPosition(Position position) async {
    if (isClosed || !_location.isValid(position)) return;
    final token = ++_locationReadToken;
    final moved = _location.hasMoved(position);
    if (!await _location.save(position) ||
        isClosed ||
        token != _locationReadToken ||
        !moved) {
      return;
    }
    final nextCoords = GeoCoordinates.fromPair(
      position.latitude,
      position.longitude,
    );
    if (nextCoords != null) {
      _maybeResetManualCityOnTravel(nextCoords);
    }
    _safeEmit(
      state.copyWith(
        locationStatus: LocationFixStatus.ok,
        hasLocation: true,
        isAddressOutdated: false,
      ),
    );
    final address = await _locationService.getAddressFromLatLng(
      position.latitude,
      position.longitude,
    );
    if (isClosed || token != _locationReadToken) return;
    final cities = state.availableCities.isEmpty
        ? await _metadata.loadCities()
        : state.availableCities;
    if (isClosed || token != _locationReadToken) return;
    _updateDetectedCity(address, cities);
    if (address != null) {
      await _pref.saveValue(CachingKey.currentAddress, address);
      if (isClosed || token != _locationReadToken) return;
      _safeEmit(
        state.copyWith(currentAddress: address, isAddressOutdated: false),
      );
    }
    await getHomeData();
  }

  bool _updateDetectedCity(
    String? address,
    List<Map<String, dynamic>> availableCities,
  ) {
    if (_manualCitySelection || address == null) return false;
    final city = HomeCityMatcher.match(
      address,
      availableCities.map((item) => item['city']?.toString() ?? ''),
    );
    if (city == state.selectedCity) return false;
    _safeEmit(
      city == null
          ? state.copyWith(clearCity: true)
          : state.copyWith(selectedCity: city),
    );
    return true;
  }

  void stopLocationListening() {
    ++_locationReadToken;
    _positionSubscription?.cancel();
    _positionSubscription = null;
  }

  Future<void> selectCity(String? city) async {
    _manualCitySelection = true;
    _manualCityCoordinates = _location.coordinates;
    if (city == state.selectedCity) return;
    _safeEmit(
      city == null || city.isEmpty
          ? state.copyWith(
              clearCity: true,
              isLoungesLoading: true,
              isManualCitySelection: true,
            )
          : state.copyWith(
              selectedCity: city,
              isLoungesLoading: true,
              isManualCitySelection: true,
            ),
    );
    await getHomeData();
  }

  /// L-13: Re-enables automatic city detection from GPS.
  Future<void> enableAutoCity() async {
    _manualCitySelection = false;
    _manualCityCoordinates = null;
    _safeEmit(
      state.copyWith(
        clearCity: true,
        isManualCitySelection: false,
        searchRadiusKm: 100.0,
        isLoungesLoading: true,
      ),
    );
    final address = state.currentAddress;
    if (address != null && state.availableCities.isNotEmpty) {
      _updateDetectedCity(address, state.availableCities);
    }
    await getHomeData();
  }

  Future<void> clearFilters() async {
    _manualCitySelection = true;
    _manualCityCoordinates = _location.coordinates;
    if (state.selectedCity == null &&
        state.selectedCategoryIds.isEmpty &&
        state.searchRadiusKm == 100.0) {
      return;
    }
    _safeEmit(
      state.copyWith(
        clearCity: true,
        selectedCategoryIds: const [],
        searchRadiusKm: 100.0,
        isLoungesLoading: true,
        isManualCitySelection: true,
      ),
    );
    await getHomeData();
  }

  void toggleCategory(String categoryId) async {
    final currentSelected = List<String>.from(state.selectedCategoryIds);
    if (currentSelected.contains(categoryId)) {
      currentSelected.remove(categoryId);
    } else {
      currentSelected.add(categoryId);
    }

    _safeEmit(
      state.copyWith(
        selectedCategoryIds: currentSelected,
        isLoungesLoading: true,
      ),
    );

    await getHomeData();
  }

  @override
  Future<void> close() {
    ++_homeDataFetchToken;
    ++_locationReadToken;
    stopLocationListening();
    return super.close();
  }
}
