import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:playspot/art_core/presentation/locale_cubit.dart';
import 'package:playspot/art_core/router/app_router.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/core/cache/preference_manager.dart';
import 'package:playspot/core/models/paginated_response.dart';
import 'package:playspot/core/notifications/notification_router.dart';
import 'package:playspot/core/notifications/push_notification_service.dart';
import 'package:playspot/core/notifications/strategies/active_session_notification_strategy.dart';
import 'package:playspot/core/notifications/strategies/announcement_notification_strategy.dart';
import 'package:playspot/core/notifications/strategies/booking_notification_strategy.dart';
import 'package:playspot/core/notifications/strategies/default_notification_strategy.dart';
import 'package:playspot/core/notifications/strategies/loyalty_notification_strategy.dart';
import 'package:playspot/core/notifications/strategies/notification_action_strategy.dart';
import 'package:playspot/core/notifications/strategies/offer_notification_strategy.dart';
import 'package:playspot/core/notifications/strategies/room_notification_strategy.dart';
import 'package:playspot/core/notifications/strategies/tournament_notification_strategy.dart';
import 'package:playspot/features/auth/data/models/user_model.dart';
import 'package:playspot/features/notifications/data/models/notification_model.dart';
import 'package:playspot/features/notifications/domain/repositories/notifications_repository.dart';
import 'package:playspot/features/notifications/presentation/notifications_cubit.dart';
import 'package:playspot/features/profile/data/models/notification_settings_model.dart';
import 'package:playspot/features/profile/domain/repositories/profile_repository.dart';
import 'package:playspot/features/profile/presentation/settings/notification_settings_cubit.dart';
import 'package:playspot/features/profile/presentation/settings/notification_settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockNotificationsRepository extends Mock
    implements NotificationsRepository {}

class _MockProfileRepository extends Mock implements ProfileRepository {}

class _MockPreferenceManager extends Mock implements PreferenceManager {}

class _InMemoryAssetLoader extends AssetLoader {
  const _InMemoryAssetLoader();

  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async {
    return {
      'settings': 'Settings',
      'general': 'General',
      'language': 'Language',
      'paymentMethods': 'Payment Methods',
      'notifications': 'Notifications',
      'pushNotifications': 'Push Notifications',
      'pushNotificationsDesc': 'Receive push alerts',
      'categories': 'Categories',
      'bookingUpdates': 'Booking Updates',
      'bookingUpdatesDesc': 'Booking alerts',
      'offersPromotions': 'Offers & Promotions',
      'offersPromotionsDesc': 'Offer alerts',
      'tournamentsAndEvents': 'Tournaments & Events',
      'tournamentsAndEventsDesc': 'Tournament alerts',
      'systemNotifications': 'System Notifications',
      'systemNotificationsDesc': 'System alerts',
      'notificationsBlockedTitle': 'Notifications are turned off',
      'notificationsBlockedDesc': 'Enable notifications in device settings.',
      'openSystemSettings': 'Open Settings',
      'promoCodeCopied': 'Promo code {} copied',
    };
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  tearDown(() {
    NotificationRouter.resetForTest();
    NotificationStrategyHelper.isAuthenticatedOverride = null;
  });

  group('N-04: Post-auth profile.language sync', () {
    test(
      'syncProfileLanguageIfNeeded writes current locale once when profile.language differs',
      () async {
        final pref = _MockPreferenceManager();
        final profileRepo = _MockProfileRepository();
        when(() => pref.currentLang()).thenReturn('en');
        when(
          () => profileRepo.getCurrentUser(),
        ).thenReturn(const UserModel(id: 'user-en'));
        when(
          () => profileRepo.getProfileLanguage(),
        ).thenAnswer((_) async => 'ar');
        when(() => profileRepo.updateLanguage('en')).thenAnswer((_) async {});

        final localeCubit = LocaleCubit(preferenceManager: pref);
        await localeCubit.syncProfileLanguageIfNeeded(
          profileRepository: profileRepo,
        );
        // Second call for the same authenticated user is a no-op
        await localeCubit.syncProfileLanguageIfNeeded(
          profileRepository: profileRepo,
        );

        verify(() => profileRepo.getProfileLanguage()).called(1);
        verify(() => profileRepo.updateLanguage('en')).called(1);
        await localeCubit.close();
      },
    );

    test(
      'syncProfileLanguageIfNeeded skips updateLanguage when profile.language already matches',
      () async {
        final pref = _MockPreferenceManager();
        final profileRepo = _MockProfileRepository();
        when(() => pref.currentLang()).thenReturn('en');
        when(
          () => profileRepo.getCurrentUser(),
        ).thenReturn(const UserModel(id: 'user-match'));
        when(
          () => profileRepo.getProfileLanguage(),
        ).thenAnswer((_) async => 'en');

        final localeCubit = LocaleCubit(preferenceManager: pref);
        await localeCubit.syncProfileLanguageIfNeeded(
          profileRepository: profileRepo,
        );

        verify(() => profileRepo.getProfileLanguage()).called(1);
        verifyNever(() => profileRepo.updateLanguage(any()));
        await localeCubit.close();
      },
    );
  });

  group('N-07: Server unread notification count before screen open', () {
    test(
      'initializeUnreadAndRealtime shows 30 unread before list is opened and increments on realtime insert',
      () async {
        final repo = _MockNotificationsRepository();
        final streamController =
            StreamController<Map<String, dynamic>>.broadcast();
        when(
          () => repo.getUnreadCount(),
        ).thenAnswer((_) async => const Right(30));
        when(
          () => repo.subscribeToNewNotifications(),
        ).thenAnswer((_) => streamController.stream);
        when(
          () => repo.markAsRead(any()),
        ).thenAnswer((_) async => const Right(null));
        when(
          () => repo.markAllAsRead(),
        ).thenAnswer((_) async => const Right(null));
        when(
          () => repo.getNotifications(
            any(),
            page: any(named: 'page'),
            pageSize: any(named: 'pageSize'),
          ),
        ).thenAnswer(
          (_) async => const Right(
            PaginatedResponse<NotificationModel>(
              items: [],
              page: 1,
              pageSize: 20,
              totalCount: 30,
            ),
          ),
        );

        final cubit = NotificationsCubit(repo);
        await cubit.initializeUnreadAndRealtime('en');

        expect(cubit.state.notifications, isEmpty);
        expect(cubit.state.unreadCount, 30);

        streamController.add({
          'id': 'notif-31',
          'title_en': 'New booking update',
          'body_en': 'Confirmed',
          'type': 'booking_confirmed',
          'is_read': false,
          'created_at': DateTime.now().toIso8601String(),
        });
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(cubit.state.unreadCount, 31);

        cubit.markAsRead('notif-31');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(cubit.state.unreadCount, 30);

        cubit.markAllAsRead();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(cubit.state.unreadCount, 0);

        await cubit.close();
        await streamController.close();
      },
    );
  });

  group('N-10: OS permission denied state in NotificationSettingsScreen', () {
    testWidgets(
      'denied permission renders blocked row with Open Settings button instead of toggles',
      (tester) async {
        final profileRepo = _MockProfileRepository();
        final pref = _MockPreferenceManager();
        var openedSettings = false;

        when(() => pref.currentLang()).thenReturn('en');
        when(() => pref.pushEnabled()).thenReturn(true);
        when(() => pref.bookingUpdatesEnabled()).thenReturn(true);
        when(() => pref.offersEnabled()).thenReturn(true);
        when(() => pref.systemNotifEnabled()).thenReturn(true);
        when(() => pref.tournamentsEnabled()).thenReturn(true);
        when(() => pref.savePushEnabled(any())).thenAnswer((_) async {});
        when(
          () => pref.saveBookingUpdatesEnabled(any()),
        ).thenAnswer((_) async {});
        when(() => pref.saveOffersEnabled(any())).thenAnswer((_) async {});
        when(() => pref.saveTournamentsEnabled(any())).thenAnswer((_) async {});
        when(() => pref.saveSystemNotifEnabled(any())).thenAnswer((_) async {});
        when(
          () => profileRepo.getNotificationSettings(),
        ).thenAnswer((_) async => const Right(NotificationSettingsModel()));

        final cubit = NotificationSettingsCubit(
          profileRepo,
          pref,
          authorizationChecker: () async => AuthorizationStatus.denied,
          openSystemSettings: () async {
            openedSettings = true;
            return true;
          },
        );
        final localeCubit = LocaleCubit(preferenceManager: pref);

        await tester.pumpWidget(
          EasyLocalization(
            supportedLocales: const [Locale('en'), Locale('ar')],
            path: 'assets/lang',
            fallbackLocale: const Locale('en'),
            startLocale: const Locale('en'),
            assetLoader: const _InMemoryAssetLoader(),
            child: Builder(
              builder: (context) => ScreenUtilInit(
                designSize: const Size(390, 844),
                builder: (_, _) => MaterialApp(
                  locale: context.locale,
                  supportedLocales: context.supportedLocales,
                  localizationsDelegates: context.localizationDelegates,
                  theme: ThemeData.light().copyWith(
                    extensions: const [PlaySpotColors.light],
                  ),
                  home: MultiBlocProvider(
                    providers: [
                      BlocProvider.value(value: cubit),
                      BlocProvider.value(value: localeCubit),
                    ],
                    child: const NotificationSettingsScreen(),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(Switch), findsNothing);
        expect(find.text('Notifications are turned off'), findsOneWidget);
        final openBtn = find.byKey(
          const Key('open_notification_settings_button'),
        );
        expect(openBtn, findsOneWidget);

        await tester.ensureVisible(openBtn);
        await tester.pumpAndSettle();
        await tester.tap(openBtn);
        await tester.pumpAndSettle();
        expect(openedSettings, isTrue);

        await cubit.close();
        await localeCubit.close();
      },
    );
  });

  group('N-14: Token sync awaits repository and catches async errors', () {
    test('syncTokenForTest catches async updateFcmToken failure', () async {
      final profileRepo = _MockProfileRepository();
      when(
        () => profileRepo.updateFcmToken('bad-token'),
      ).thenAnswer((_) async => throw StateError('network failed'));

      await expectLater(
        PushNotificationService.instance.syncTokenForTest(
          'bad-token',
          profileRepo,
        ),
        completes,
      );
      verify(() => profileRepo.updateFcmToken('bad-token')).called(1);
    });
  });

  group('N-16 & N-22: NotificationRouter auth detour replay & all strategies', () {
    GoRouter buildTestRouter(List<String> visitedRoutes) {
      Widget page(String label) {
        visitedRoutes.add(label);
        return Scaffold(body: Text(label));
      }

      return GoRouter(
        navigatorKey: AppRouter.navigatorKey,
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            name: RouterKeys.home,
            builder: (_, _) => page('home'),
          ),
          GoRoute(
            path: RouterKeys.signIn,
            name: RouterKeys.signIn,
            builder: (_, _) => page('signIn'),
          ),
          GoRoute(
            path: RouterKeys.bookingDetails,
            name: RouterKeys.bookingDetails,
            builder: (_, state) =>
                page('bookingDetails:${state.pathParameters['id']}'),
          ),
          GoRoute(
            path: RouterKeys.myBookings,
            name: RouterKeys.myBookings,
            builder: (_, _) => page('myBookings'),
          ),
          GoRoute(
            path: RouterKeys.activeSession,
            name: RouterKeys.activeSession,
            builder: (_, _) => page('activeSession'),
          ),
          GoRoute(
            path: RouterKeys.roomDetails,
            name: RouterKeys.roomDetails,
            builder: (_, state) =>
                page('roomDetails:${state.pathParameters['roomId']}'),
          ),
          GoRoute(
            path: RouterKeys.loungeDetails,
            name: RouterKeys.loungeDetails,
            builder: (_, _) => page('loungeDetails'),
          ),
          GoRoute(
            path: RouterKeys.myVouchers,
            name: RouterKeys.myVouchers,
            builder: (_, _) => page('myVouchers'),
          ),
          GoRoute(
            path: RouterKeys.redeemPoints,
            name: RouterKeys.redeemPoints,
            builder: (_, _) => page('redeemPoints'),
          ),
          GoRoute(
            path: RouterKeys.tournaments,
            name: RouterKeys.tournaments,
            builder: (_, _) => page('tournaments'),
          ),
          GoRoute(
            path: RouterKeys.tournamentDetails,
            name: RouterKeys.tournamentDetails,
            builder: (_, state) =>
                page('tournamentDetails:${state.pathParameters['id']}'),
          ),
          GoRoute(
            path: RouterKeys.tournamentMatch,
            name: RouterKeys.tournamentMatch,
            builder: (_, state) => page(
              'tournamentMatch:${state.pathParameters['id']}:${state.pathParameters['matchId']}',
            ),
          ),
          GoRoute(
            path: RouterKeys.notifications,
            name: RouterKeys.notifications,
            builder: (_, _) => page('notifications'),
          ),
        ],
      );
    }

    testWidgets(
      'N-16: signed-out booking tap detours to signIn, preserves payload, and replays to bookingDetails after sign-in',
      (tester) async {
        final visited = <String>[];
        final router = buildTestRouter(visited);
        var authenticated = false;
        NotificationStrategyHelper.isAuthenticatedOverride = () =>
            authenticated;

        await tester.pumpWidget(MaterialApp.router(routerConfig: router));
        await tester.pumpAndSettle();

        // Tap booking notification while signed out
        NotificationRouter.navigate({
          'type': 'booking_confirmed',
          'booking_id': 'bk-123',
        });
        await tester.pumpAndSettle();

        expect(find.text('signIn'), findsOneWidget);
        expect(NotificationRouter.hasPending, isTrue);
        expect(NotificationRouter.pendingData?['booking_id'], 'bk-123');

        // User signs in -> replay pending notification
        authenticated = true;
        NotificationRouter.handlePending();
        await tester.pumpAndSettle();

        expect(find.text('bookingDetails:bk-123'), findsOneWidget);
        expect(NotificationRouter.hasPending, isFalse);
      },
    );

    testWidgets(
      'N-16: custom handler declining a payload does not fall through to registry',
      (tester) async {
        final visited = <String>[];
        final router = buildTestRouter(visited);
        NotificationStrategyHelper.isAuthenticatedOverride = () => true;

        await tester.pumpWidget(MaterialApp.router(routerConfig: router));
        await tester.pumpAndSettle();

        NotificationRouter.configure((_) => NotificationHandleOutcome.declined);
        NotificationRouter.navigate({
          'type': 'booking_confirmed',
          'booking_id': 'bk-declined',
        });
        await tester.pumpAndSettle();

        expect(visited, ['home']);
      },
    );

    final strategyCases =
        <
          ({
            String name,
            NotificationActionStrategy strategy,
            Map<String, dynamic> payload,
            String expectedRoute,
          })
        >[
          (
            name: 'BookingNotificationStrategy',
            strategy: const BookingNotificationStrategy(),
            payload: {'type': 'booking_confirmed', 'booking_id': 'b-1'},
            expectedRoute: 'bookingDetails:b-1',
          ),
          (
            name: 'ActiveSessionNotificationStrategy',
            strategy: const ActiveSessionNotificationStrategy(),
            payload: {'type': 'active_session', 'session_id': 's-1'},
            expectedRoute: 'activeSession',
          ),
          (
            name: 'RoomNotificationStrategy',
            strategy: const RoomNotificationStrategy(),
            payload: {'type': 'room', 'room_id': 'r-1'},
            expectedRoute: 'roomDetails:r-1',
          ),
          (
            name: 'OfferNotificationStrategy',
            strategy: const OfferNotificationStrategy(),
            payload: {'type': 'offer'},
            expectedRoute: 'myVouchers',
          ),
          (
            name: 'LoyaltyNotificationStrategy',
            strategy: const LoyaltyNotificationStrategy(),
            payload: {'type': 'loyalty_points'},
            expectedRoute: 'redeemPoints',
          ),
          (
            name: 'TournamentNotificationStrategy',
            strategy: const TournamentNotificationStrategy(),
            payload: {'type': 'tournament_match', 'tournament_id': 't-1'},
            expectedRoute: 'tournamentDetails:t-1',
          ),
          (
            name: 'DefaultNotificationStrategy',
            strategy: const DefaultNotificationStrategy(),
            payload: {'type': 'general'},
            expectedRoute: 'notifications',
          ),
        ];

    for (final c in strategyCases) {
      testWidgets(
        'N-22: ${c.name} handles unauthenticated (deferredForAuth) and authenticated (${c.expectedRoute})',
        (tester) async {
          final visited = <String>[];
          final router = buildTestRouter(visited);
          var authenticated = false;
          NotificationStrategyHelper.isAuthenticatedOverride = () =>
              authenticated;

          await tester.pumpWidget(MaterialApp.router(routerConfig: router));
          await tester.pumpAndSettle();

          expect(c.strategy.canHandle(c.payload), isTrue);

          final unauthOutcome = c.strategy.handle(c.payload);
          await tester.pumpAndSettle();
          expect(unauthOutcome, NotificationHandleOutcome.deferredForAuth);
          expect(find.text('signIn'), findsOneWidget);

          authenticated = true;
          final authOutcome = c.strategy.handle(c.payload);
          await tester.pumpAndSettle();
          expect(authOutcome, NotificationHandleOutcome.handled);
          expect(find.text(c.expectedRoute), findsOneWidget);
        },
      );
    }

    testWidgets(
      'N-22: AnnouncementNotificationStrategy handles unauthenticated (deferredForAuth) and authenticated (dialog)',
      (tester) async {
        final visited = <String>[];
        final router = buildTestRouter(visited);
        var authenticated = false;
        NotificationStrategyHelper.isAuthenticatedOverride = () =>
            authenticated;

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, _) => MaterialApp.router(
              theme: ThemeData.light().copyWith(
                extensions: const [PlaySpotColors.light],
              ),
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        const strategy = AnnouncementNotificationStrategy();
        final payload = {
          'type': 'announcement',
          'announcement_title': 'Big Update',
          'announcement_body': 'Check out new features',
        };
        expect(strategy.canHandle(payload), isTrue);

        expect(
          strategy.handle(payload),
          NotificationHandleOutcome.deferredForAuth,
        );
        await tester.pumpAndSettle();
        expect(visited.last, 'signIn');

        authenticated = true;
        expect(strategy.handle(payload), NotificationHandleOutcome.handled);
        await tester.pumpAndSettle();
        expect(find.text('Big Update'), findsOneWidget);
      },
    );
  });
}
