import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:playspot/art_core/router/app_router.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/back_button_widget.dart';
import 'package:playspot/core/cache/preference_manager.dart';
import 'package:playspot/core/error/failures.dart';
import 'package:playspot/core/error/supabase_error_mapper.dart';
import 'package:playspot/core/services/deep_link_service.dart';
import 'package:playspot/features/auth/data/models/user_model.dart';
import 'package:playspot/features/auth/domain/repositories/auth_repository.dart';
import 'package:playspot/features/favorites/data/datasources/remote/favorites_remote_data_source.dart';
import 'package:playspot/features/favorites/data/repositories/favorites_repository_impl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockDeepLinkService extends Mock implements DeepLinkService {}

class _MockBuildContext extends Mock implements BuildContext {}

class _MockGoRouterState extends Mock implements GoRouterState {}

class _MockFavoritesRemoteDataSource extends Mock
    implements FavoritesRemoteDataSource {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    registerFallbackValue(Uri.parse('https://example.invalid'));
  });

  group('Q-02: SupabaseErrorMapper table-driven SQLSTATE mapping', () {
    final cases = <({String code, Type expectedType})>[
      (code: '23P01', expectedType: BookingConflictFailure),
      (code: '23505', expectedType: DuplicateRecordFailure),
      (code: '23503', expectedType: ForeignKeyFailure),
      (code: '23502', expectedType: ValidationFailure),
      (code: '23514', expectedType: ValidationFailure),
      (code: '22023', expectedType: ValidationFailure),
      (code: '22P02', expectedType: ValidationFailure),
      (code: 'P0002', expectedType: NotFoundFailure),
      (code: 'PGRST116', expectedType: NotFoundFailure),
      (code: '55000', expectedType: StateConflictFailure),
      (code: '40001', expectedType: StateConflictFailure),
      (code: '40P01', expectedType: StateConflictFailure),
      (code: '57014', expectedType: NetworkFailure),
      (code: '28000', expectedType: SessionExpiredFailure),
      (code: 'PGRST301', expectedType: SessionExpiredFailure),
      (code: 'PGRST302', expectedType: SessionExpiredFailure),
      (code: 'PGRST303', expectedType: SessionExpiredFailure),
      (code: '42501', expectedType: PermissionDeniedFailure),
    ];

    for (final c in cases) {
      test('maps ${c.code} to ${c.expectedType}', () {
        final failure = SupabaseErrorMapper.mapPostgrestException(
          PostgrestException(message: 'booking error details', code: c.code),
        );
        expect(failure.runtimeType, c.expectedType);
      });
    }

    test(
      'M-14: 23505 mentioning booking is NOT misclassified as a review error',
      () {
        final failure = SupabaseErrorMapper.mapPostgrestException(
          const PostgrestException(
            message:
                'duplicate key value violates unique constraint "bookings_pkey"',
            code: '23505',
          ),
        );
        expect(failure, isA<DuplicateRecordFailure>());
        expect(failure.message.toLowerCase(), isNot(contains('review')));
      },
    );

    test(
      'Q-02: 23505 unique_user_lounge_favorite returns favorite message and FavoritesRepositoryImpl treats it as silent success',
      () async {
        final failure = SupabaseErrorMapper.mapPostgrestException(
          const PostgrestException(
            message:
                'duplicate key value violates unique constraint "unique_user_lounge_favorite"',
            code: '23505',
          ),
        );
        expect(failure, isA<DuplicateRecordFailure>());
        expect(failure.message, 'This lounge is already in your favorites.');

        final remote = _MockFavoritesRemoteDataSource();
        when(() => remote.addFavorite('lounge-1')).thenThrow(
          const PostgrestException(
            message:
                'duplicate key value violates unique constraint "unique_user_lounge_favorite"',
            code: '23505',
          ),
        );
        final repo = FavoritesRepositoryImpl(remote);
        final res = await repo.addFavorite('lounge-1');
        expect(res.isRight(), isTrue);
      },
    );

    test('unknown code logs raw code and returns UnknownSupabaseFailure', () {
      String? loggedCode;
      String? loggedMessage;
      final failure = SupabaseErrorMapper.mapPostgrestException(
        const PostgrestException(message: 'mystery failure', code: '99XYZ'),
        onUnknownCode: (code, msg) {
          loggedCode = code;
          loggedMessage = msg;
        },
      );
      expect(failure, isA<UnknownSupabaseFailure>());
      expect(loggedCode, '99XYZ');
      expect(loggedMessage, 'mystery failure');
    });
  });

  group('Q-07: Icon-only controls expose Semantics labels', () {
    testWidgets('BackButtonWidget exposes button semantics with label', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, _) => MaterialApp(
            theme: ThemeData.light().copyWith(
              extensions: const [PlaySpotColors.light],
            ),
            home: const Scaffold(body: BackButtonWidget(semanticLabel: 'Back')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('Back'), findsOneWidget);
      handle.dispose();
    });
  });

  group('Q-08: Pure GoRouter.redirect & deduplicated DeepLinkService', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await PreferenceManager.init();
      await GetIt.instance.reset();
    });

    tearDown(() async {
      await GetIt.instance.reset();
    });

    test('evaluateRedirect does NOT trigger DeepLinkService side effects', () {
      final authRepo = _MockAuthRepository();
      final deepLink = _MockDeepLinkService();
      when(() => authRepo.getCurrentUser()).thenReturn(null);
      GetIt.instance.registerSingleton<AuthRepository>(authRepo);
      GetIt.instance.registerSingleton<DeepLinkService>(deepLink);

      final router = AppRouter(authStateStream: const Stream.empty());
      final state = _MockGoRouterState();
      when(
        () => state.uri,
      ).thenReturn(Uri.parse('https://playspot.app/?ref=PLAY123'));
      when(() => state.name).thenReturn(null);

      router.evaluateRedirect(_MockBuildContext(), state);
      router.evaluateRedirect(_MockBuildContext(), state);

      verifyNever(() => deepLink.handleIncomingUri(any()));
      router.dispose();
    });

    test(
      'DeepLinkService processes a referral URI once and ignores OAuth callbacks',
      () {
        final prefs = PreferenceManager();
        final service = DeepLinkService(prefs);

        final refUri = Uri.parse('https://playspot.app/?ref=PLAY2026');
        expect(service.handleIncomingUri(refUri), isTrue);
        expect(prefs.getPendingReferralCode(), 'PLAY2026');
        // Duplicate evaluation is a no-op
        expect(service.handleIncomingUri(refUri), isFalse);

        // OAuth PKCE callback must never overwrite referral code
        final oauthUri = Uri.parse(
          'com.playspot.client://login-callback?code=AUTH1234',
        );
        expect(service.handleIncomingUri(oauthUri), isFalse);
        expect(prefs.getPendingReferralCode(), 'PLAY2026');
      },
    );
  });

  group('Q-09: Logout clears all personal data from PreferenceManager', () {
    test(
      'clearUserData wipes tokens, profile, coordinates, reviews, and Apple profile',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final manager = PreferenceManager(prefs: prefs);

        await manager.saveUserData(
          const UserModel(id: 'u-1', name: 'Salah', phone: '01000000000'),
        );
        await manager.saveUserId('u-1');
        await manager.saveFullName('Salah');
        await manager.savePhoneNumber('01000000000');
        await manager.saveAuthToken('jwt-token');
        await manager.saveFCMToken('fcm-123');
        await manager.saveCoordinates(30.0444, 31.2357);
        await manager.addConfirmedReviewedBooking('bk-1');
        await manager.saveAppleProfile(
          appleUserId: 'apple-1',
          email: 'a@b.com',
          name: 'Salah',
        );
        await manager.saveIsLoggedIn(true);

        await manager.clearUserData();

        expect(manager.isLoggedIn, isFalse);
        expect(manager.getUserData(), isNull);
        expect(manager.userId(), isEmpty);
        expect(manager.fullName(), isEmpty);
        expect(manager.phoneNumber(), isEmpty);
        expect(manager.authToken(), isEmpty);
        expect(manager.fcmToken(), isEmpty);
        expect(manager.savedCoordinates(), isNull);
        expect(manager.getConfirmedReviewedBookings(), isEmpty);
        expect(manager.getAppleProfile('apple-1'), isNull);
      },
    );
  });
}
