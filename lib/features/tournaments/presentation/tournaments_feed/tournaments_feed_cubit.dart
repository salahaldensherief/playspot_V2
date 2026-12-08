import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';
import 'package:playspot/art_core/utils/app_logger.dart';
import 'package:playspot/core/services/location_service.dart';
import 'package:playspot/features/profile/domain/repositories/profile_repository.dart';
import '../../domain/usecases/get_tournaments_usecase.dart';
import 'tournaments_feed_state.dart';

class TournamentsFeedCubit extends Cubit<TournamentsFeedState> {
  final GetTournamentsUseCase _getTournamentsUseCase;
  final LocationService _locationService;
  final ProfileRepository? _profileRepository;
  Timer? _debounceTimer;
  int _requestGeneration = 0;

  TournamentsFeedCubit(
    this._getTournamentsUseCase,
    this._locationService, [
    this._profileRepository,
  ]) : super(const TournamentsFeedState());

  @override
  Future<void> close() {
    _debounceTimer?.cancel();
    return super.close();
  }

  Future<void> loadTournaments({bool isRefresh = false}) async {
    if (!isRefresh && state.status == TournamentsFeedStatus.loading) return;
    final requestGeneration = ++_requestGeneration;

    emit(
      state.copyWith(status: TournamentsFeedStatus.loading, errorMessage: null),
    );

    Position? position;
    try {
      position = await _locationService.getCurrentLocation();
    } on Object catch (e) {
      AppLogger.debug('TournamentsFeedCubit location lookup skipped: $e');
    }
    if (isClosed || requestGeneration != _requestGeneration) return;

    final bool locationDisabled = position == null;
    final String? userCityId = _profileRepository?.getCurrentUser()?.cityId;
    final String? effectiveCity =
        state.selectedCityId ?? (locationDisabled ? userCityId : null);

    final result = await _getTournamentsUseCase(
      game: state.selectedGame,
      cityId: effectiveCity,
      statusFilter: state.selectedStatus,
      searchQuery: state.searchQuery,
      latitude: position?.latitude,
      longitude: position?.longitude,
    );
    if (isClosed || requestGeneration != _requestGeneration) return;

    result.fold(
      (failure) {
        emit(
          state.copyWith(
            status: TournamentsFeedStatus.failure,
            isLocationDisabled: locationDisabled,
            errorMessage: failure.message,
          ),
        );
      },
      (tournaments) {
        final availableGames = [
          ...state.availableGames,
          ...tournaments.map((t) => t.game),
        ].where((g) => g.isNotEmpty).toSet().toList()..sort();

        emit(
          state.copyWith(
            status: TournamentsFeedStatus.success,
            isLocationDisabled: locationDisabled,
            tournaments: tournaments,
            availableGames: availableGames,
          ),
        );
      },
    );
  }

  void onSearchChanged(String query) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 400), () {
      emit(state.copyWith(searchQuery: query));
      loadTournaments(isRefresh: true);
    });
  }

  void filterByGame(String? game) {
    if (state.selectedGame == game) return;
    emit(state.copyWith(selectedGame: game));
    loadTournaments(isRefresh: true);
  }

  void filterByCity(String? cityId) {
    if (state.selectedCityId == cityId) return;
    emit(state.copyWith(selectedCityId: cityId));
    loadTournaments(isRefresh: true);
  }

  void filterByStatus(String? status) {
    if (state.selectedStatus == status) return;
    emit(state.copyWith(selectedStatus: status));
    loadTournaments(isRefresh: true);
  }

  void clearFilters() {
    _debounceTimer?.cancel();
    emit(
      state.copyWith(selectedGame: null, selectedStatus: null, searchQuery: ''),
    );
    loadTournaments(isRefresh: true);
  }
}
