import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../support/local_translations_loader.dart';
import 'package:playspot/art_core/presentation/locale_cubit.dart';
import 'package:playspot/art_core/theme/app_theme.dart';
import 'package:playspot/core/cache/preference_manager.dart';
import 'package:playspot/core/error/failures.dart';
import 'package:playspot/core/models/geo_coordinates.dart';
import 'package:playspot/core/services/location_service.dart';
import 'package:playspot/core/utils/repository_helper.dart';
import 'package:playspot/features/favorites/presentation/favorites_cubit.dart';
import 'package:playspot/features/favorites/presentation/favorites_state.dart';
import 'package:playspot/features/home/data/models/home_params.dart';
import 'package:playspot/features/home/data/models/lounge_model.dart';
import 'package:playspot/features/home/domain/repositories/home_repository.dart';
import 'package:playspot/features/home/presentation/home_cubit.dart';
import 'package:playspot/features/home/presentation/home_location_tracker.dart';
import 'package:playspot/features/home/presentation/home_state.dart';
import 'package:playspot/features/home/presentation/widgets/home_lounge_list.dart';
import 'package:playspot/features/tournaments/domain/usecases/get_home_tournament_usecase.dart';
import 'package:playspot/features/tournaments/domain/usecases/get_my_active_tournament_usecase.dart';
import 'package:playspot/features/tournaments/domain/usecases/get_tournaments_usecase.dart';

class _MockPreferenceManager extends Mock implements PreferenceManager {}

class _MockHomeRepository extends Mock implements HomeRepository {}

class _MockLocationService extends Mock implements LocationService {}

class _MockGetTournamentsUseCase extends Mock
    implements GetTournamentsUseCase {}

class _MockGetHomeTournamentUseCase extends Mock
    implements GetHomeTournamentUseCase {}

class _MockGetMyActiveTournamentUseCase extends Mock
    implements GetMyActiveTournamentUseCase {}

class _MockHomeCubit extends Mock implements HomeCubit {}

class _MockFavoritesCubit extends Mock implements FavoritesCubit {}

class _MockLocaleCubit extends Mock implements LocaleCubit {}

class _TestRepoHelper with RepositoryHelper {}

Position _position({
  double lat = 30.0444,
  double lng = 31.2357,
  required DateTime timestamp,
  double accuracy = 25.0,
}) {
  return Position(
    longitude: lng,
    latitude: lat,
    timestamp: timestamp,
    accuracy: accuracy,
    altitude: 0,
    altitudeAccuracy: 0,
    heading: 0,
    headingAccuracy: 0,
    speed: 0,
    speedAccuracy: 0,
  );
}

LoungeModel _lounge({
  String id = 'lounge-1',
  String name = 'Arena Cairo',
  double distance = 2.4,
  bool distanceIsApproximate = false,
  double pricePerHour = 100,
}) {
  return LoungeModel(
    id: id,
    name: name,
    imageUrl: '',
    location: 'Downtown',
    city: 'Cairo',
    rating: 4.8,
    pricePerHour: pricePerHour,
    distance: distance,
    distanceIsApproximate: distanceIsApproximate,
    isOpen: true,
    openingTime: '10:00',
    closingTime: '23:00',
    lat: 30.056,
    lng: 31.242,
  );
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    registerFallbackValue(const GetLoungesParams());
  });

  group(
    'L-01 & L-12: Stale/inaccurate fix rejection and atomic coordinates',
    () {
      test(
        '3-day-old fix returns null and does not write preferences',
        () async {
          final now = DateTime.utc(2026, 12, 7, 12, 0);
          final staleFix = _position(
            timestamp: now.subtract(const Duration(days: 3)),
            accuracy: 20,
          );

          final service = LocationServiceImpl(
            checkPermissionFn: () async => LocationPermission.whileInUse,
            isServiceEnabledFn: () async => false,
            getLastKnownPositionFn: () async => staleFix,
            nowProvider: () => now,
          );

          final result = await service.getCurrentLocationWithStatus();
          expect(result.position, isNull);
          expect(result.status, LocationFixStatus.serviceDisabled);
          expect(await service.getCurrentLocation(), isNull);

          final pref = _MockPreferenceManager();
          final tracker = HomeLocationTracker(pref);
          final saved = await tracker.save(staleFix);
          expect(saved, isFalse);
          verifyNever(() => pref.saveCoordinates(any(), any()));
          verifyNever(() => pref.saveLatitude(any()));
          verifyNever(() => pref.saveLongitude(any()));
        },
      );

      test('coarse fix (>2 km accuracy) is rejected', () async {
        final now = DateTime.utc(2026, 12, 7, 12, 0);
        final coarseFix = _position(
          timestamp: now.subtract(const Duration(seconds: 10)),
          accuracy: 3500,
        );

        final service = LocationServiceImpl(
          checkPermissionFn: () async => LocationPermission.whileInUse,
          isServiceEnabledFn: () async => true,
          getCurrentPositionFn: () async => coarseFix,
          nowProvider: () => now,
        );

        final result = await service.getCurrentLocationWithStatus();
        expect(result.position, isNull);
        expect(result.status, LocationFixStatus.staleOrInaccurate);
      });

      test(
        'fresh accurate fix is accepted and saved atomically in one call',
        () async {
          final now = DateTime.now();
          final freshFix = _position(
            timestamp: now.subtract(const Duration(seconds: 15)),
            accuracy: 18,
          );
          final pref = _MockPreferenceManager();
          when(
            () => pref.saveCoordinates(any(), any()),
          ).thenAnswer((_) async {});

          final tracker = HomeLocationTracker(pref);
          final saved = await tracker.save(freshFix);
          expect(saved, isTrue);
          verify(() => pref.saveCoordinates(30.0444, 31.2357)).called(1);
          verifyNever(() => pref.saveLatitude(any()));
          verifyNever(() => pref.saveLongitude(any()));
        },
      );
    },
  );

  group('L-06: Permission denied and deniedForever coverage', () {
    test('returns permissionDenied when user denies request', () async {
      final service = LocationServiceImpl(
        checkPermissionFn: () async => LocationPermission.denied,
        requestPermissionFn: () async => LocationPermission.denied,
      );

      final result = await service.getCurrentLocationWithStatus();
      expect(result.position, isNull);
      expect(result.status, LocationFixStatus.permissionDenied);
    });

    test('returns permissionDeniedForever when permanently denied', () async {
      final service = LocationServiceImpl(
        checkPermissionFn: () async => LocationPermission.deniedForever,
      );

      final result = await service.getCurrentLocationWithStatus();
      expect(result.position, isNull);
      expect(result.status, LocationFixStatus.permissionDeniedForever);
    });
  });

  group('L-04: TimeoutException maps to NetworkFailure', () {
    test(
      'callRepository converts TimeoutException into NetworkFailure',
      () async {
        final helper = _TestRepoHelper();
        final result = await helper.callRepository<void>(
          () => throw TimeoutException('discover_lounges timed out'),
        );
        expect(result.isLeft(), isTrue);
        result.fold(
          (failure) => expect(failure, isA<NetworkFailure>()),
          (_) => fail('Expected Left(NetworkFailure)'),
        );
      },
    );
  });

  group('L-03: Failure state with non-empty list keeps rendering list', () {
    testWidgets(
      'renders loaded lounges and inline retry banner instead of error screen',
      (tester) async {
        final cubit = _MockHomeCubit();
        final favoritesCubit = _MockFavoritesCubit();
        final localeCubit = _MockLocaleCubit();
        final failureWithCached = HomeState(
          status: HomeStatus.failure,
          nearestLounges: [_lounge(name: 'Cached Arena')],
        );
        when(() => cubit.state).thenReturn(failureWithCached);
        when(() => cubit.stream).thenAnswer((_) => const Stream.empty());
        when(() => cubit.close()).thenAnswer((_) async {});
        when(() => favoritesCubit.state).thenReturn(const FavoritesState());
        when(
          () => favoritesCubit.stream,
        ).thenAnswer((_) => const Stream.empty());
        when(() => favoritesCubit.close()).thenAnswer((_) async {});
        when(() => localeCubit.state).thenReturn(const Locale('en'));
        when(() => localeCubit.stream).thenAnswer((_) => const Stream.empty());
        when(() => localeCubit.close()).thenAnswer((_) async {});

        await tester.pumpWidget(
          EasyLocalization(
            supportedLocales: const [Locale('en'), Locale('ar')],
            path: 'assets/lang',
            startLocale: const Locale('en'),
            fallbackLocale: const Locale('en'),
            assetLoader: const LocalTranslationsLoader(),
            child: Builder(
              builder: (context) => ScreenUtilInit(
                designSize: const Size(390, 844),
                builder: (_, _) => MaterialApp(
                  locale: context.locale,
                  supportedLocales: context.supportedLocales,
                  localizationsDelegates: context.localizationDelegates,
                  theme: AppTheme.darkTheme,
                  home: BlocProvider<LocaleCubit>.value(
                    value: localeCubit,
                    child: BlocProvider<HomeCubit>.value(
                      value: cubit,
                      child: BlocProvider<FavoritesCubit>.value(
                        value: favoritesCubit,
                        child: const Scaffold(
                          body: CustomScrollView(slivers: [HomeLoungeList()]),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.text('Cached Arena'), findsOneWidget);
        expect(
          find.byKey(const Key('home_refresh_failure_banner')),
          findsOneWidget,
        );
      },
    );
  });

  group(
    'L-05, L-09, L-13: HomeCubit location sort, distance preservation, and city reset',
    () {
      HomeCubit buildCubit({
        required _MockHomeRepository repo,
        required _MockLocationService locationService,
        required _MockPreferenceManager pref,
        Stream<Position> Function()? positions,
      }) {
        return HomeCubit(
          repo,
          locationService,
          _MockGetTournamentsUseCase(),
          _MockGetHomeTournamentUseCase(),
          _MockGetMyActiveTournamentUseCase(),
          preferenceManager: pref,
          positions: positions,
        );
      }

      test('L-05: sends top_rated when coordinates are null', () async {
        final repo = _MockHomeRepository();
        final locationService = _MockLocationService();
        final pref = _MockPreferenceManager();

        when(() => pref.savedCoordinates()).thenReturn(null);
        when(() => pref.latitude()).thenReturn('');
        when(() => pref.longitude()).thenReturn('');
        when(() => pref.saveValue(any(), any())).thenAnswer((_) async {});
        GetLoungesParams? captured;
        when(() => repo.getLounges(any())).thenAnswer((inv) async {
          captured = inv.positionalArguments.first as GetLoungesParams;
          return Right([_lounge(distance: 0)]);
        });

        final cubit = buildCubit(
          repo: repo,
          locationService: locationService,
          pref: pref,
        );
        await cubit.getHomeData();

        expect(captured?.sortType, 'top_rated');
        expect(captured?.radiusKm, isNull);
        expect(cubit.state.hasLocation, isFalse);
        await cubit.close();
      });

      test(
        'L-09: refresh with same coordinates keeps server distance exact',
        () async {
          final repo = _MockHomeRepository();
          final locationService = _MockLocationService();
          final pref = _MockPreferenceManager();

          when(
            () => pref.savedCoordinates(),
          ).thenReturn(GeoCoordinates.fromPair(30.0444, 31.2357));
          when(() => pref.saveValue(any(), any())).thenAnswer((_) async {});
          when(() => repo.getLounges(any())).thenAnswer(
            (_) async =>
                Right([_lounge(distance: 1.7, distanceIsApproximate: false)]),
          );

          final cubit = buildCubit(
            repo: repo,
            locationService: locationService,
            pref: pref,
          );
          await cubit.getHomeData();
          expect(cubit.state.nearestLounges.first.distance, 1.7);
          expect(
            cubit.state.nearestLounges.first.distanceIsApproximate,
            isFalse,
          );

          await cubit.getHomeData();
          expect(cubit.state.nearestLounges.first.distance, 1.7);
          expect(
            cubit.state.nearestLounges.first.distanceIsApproximate,
            isFalse,
          );
          await cubit.close();
        },
      );

      test('L-13: manual city resets after travelling > 25 km', () async {
        final repo = _MockHomeRepository();
        final locationService = _MockLocationService();
        final pref = _MockPreferenceManager();
        final controller = StreamController<Position>();

        when(
          () => pref.savedCoordinates(),
        ).thenReturn(GeoCoordinates.fromPair(30.0444, 31.2357));
        when(() => pref.saveCoordinates(any(), any())).thenAnswer((_) async {});
        when(() => pref.saveValue(any(), any())).thenAnswer((_) async {});
        when(() => pref.getValue(any())).thenReturn('');
        when(
          () => repo.getLounges(any()),
        ).thenAnswer((_) async => Right([_lounge()]));
        when(() => repo.getAvailableCities()).thenAnswer(
          (_) async => const Right([
            {'city': 'Cairo', 'lounges_count': 2},
            {'city': 'Alexandria', 'lounges_count': 1},
          ]),
        );
        when(
          () => locationService.getAddressFromLatLng(any(), any()),
        ).thenAnswer((_) async => 'Smouha, Alexandria');

        final cubit = buildCubit(
          repo: repo,
          locationService: locationService,
          pref: pref,
          positions: () => controller.stream,
        );

        await cubit.selectCity('Cairo');
        expect(cubit.state.isManualCitySelection, isTrue);
        expect(cubit.state.selectedCity, 'Cairo');

        cubit.startLocationListening();
        controller.add(
          _position(
            lat: 31.2001,
            lng: 29.9187,
            timestamp: DateTime.now(),
            accuracy: 20,
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));

        expect(cubit.state.isManualCitySelection, isFalse);
        expect(cubit.state.selectedCity, 'Alexandria');

        await controller.close();
        await cubit.close();
      });
    },
  );
}
