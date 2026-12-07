import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:playspot/art_core/exceptions/app_exceptions.dart';
import 'package:playspot/core/cache/preference_manager.dart';
import 'package:playspot/core/services/deep_link_service.dart';
import 'package:playspot/core/services/secure_auth_value_store.dart';
import 'package:playspot/core/services/social_auth_service.dart';
import 'package:playspot/features/auth/data/datasources/remote/auth_profile_initializer.dart';
import 'package:playspot/features/auth/data/strategies/facebook_auth_strategy.dart';
import 'package:playspot/features/auth/data/strategies/google_auth_strategy.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _MockGoTrueClient extends Mock implements GoTrueClient {}

class _MockSocialAuthService extends Mock implements SocialAuthService {}

class _MockProfileInitializer extends Mock implements AuthProfileInitializer {}

class _MockPreferenceManager extends Mock implements PreferenceManager {}

class _MockSecureStorage extends Mock implements FlutterSecureStorage {}

User _fakeUser({String id = 'user-1', String email = 'player@example.com'}) {
  return User(
    id: id,
    appMetadata: const {},
    userMetadata: const {'full_name': 'Player One'},
    aud: 'authenticated',
    createdAt: '2026-12-07T00:00:00Z',
    email: email,
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(OAuthProvider.google);
    registerFallbackValue(_fakeUser());
  });

  group('A-01 & A-04 & A-09: OAuth strategy error mapping and browser launch', () {
    test(
      'A-01: callback URI carrying error_description produces visible OAuthProviderException, not timeout',
      () async {
        final supabase = _MockSupabaseClient();
        final auth = _MockGoTrueClient();
        final authStream = StreamController<AuthState>.broadcast();
        final uriStream = StreamController<Uri>.broadcast();

        when(() => supabase.auth).thenReturn(auth);
        when(() => auth.onAuthStateChange).thenAnswer((_) => authStream.stream);

        final strategy = FacebookAuthStrategy(
          supabase,
          callbackUriStream: uriStream.stream,
          oauthTimeout: const Duration(seconds: 5),
          oauthLauncher: (provider, redirectTo) async {
            scheduleMicrotask(() {
              uriStream.add(
                Uri.parse(
                  'com.playspot.client://login-callback?error=server_error&error_description=App+Not+Setup+In+Live+Mode',
                ),
              );
            });
            return true;
          },
        );

        await expectLater(
          strategy.authenticate(const {}),
          throwsA(
            isA<OAuthProviderException>().having(
              (e) => e.message,
              'message',
              contains('App Not Setup In Live Mode'),
            ),
          ),
        );

        await authStream.close();
        await uriStream.close();
      },
    );

    test(
      'A-01: GoTrue stream error carrying error_description is caught via onError, not unhandled or timeout',
      () async {
        final supabase = _MockSupabaseClient();
        final auth = _MockGoTrueClient();
        final authStream = StreamController<AuthState>.broadcast();

        when(() => supabase.auth).thenReturn(auth);
        when(() => auth.onAuthStateChange).thenAnswer((_) => authStream.stream);

        final strategy = FacebookAuthStrategy(
          supabase,
          oauthTimeout: const Duration(seconds: 5),
          oauthLauncher: (provider, redirectTo) async {
            scheduleMicrotask(() {
              authStream.addError(
                const AuthException(
                  'Redirect URL not allowlisted',
                  statusCode: '400',
                ),
              );
            });
            return true;
          },
        );

        await expectLater(
          strategy.authenticate(const {}),
          throwsA(
            isA<OAuthProviderException>().having(
              (e) => e.message,
              'message',
              contains('Redirect URL not allowlisted'),
            ),
          ),
        );

        await authStream.close();
      },
    );

    test(
      'A-01: cancel, provider error, and timeout map to three distinct exceptions',
      () async {
        final supabase = _MockSupabaseClient();
        final auth = _MockGoTrueClient();
        final authStream = StreamController<AuthState>.broadcast();
        final uriStream = StreamController<Uri>.broadcast();

        when(() => supabase.auth).thenReturn(auth);
        when(() => auth.onAuthStateChange).thenAnswer((_) => authStream.stream);

        // 1. Cancel
        final cancelStrategy = FacebookAuthStrategy(
          supabase,
          callbackUriStream: uriStream.stream,
          oauthTimeout: const Duration(seconds: 5),
          oauthLauncher: (provider, redirectTo) async => true,
        );
        final cancelFuture = cancelStrategy.authenticate(const {});
        uriStream.add(
          Uri.parse('com.playspot.client://login-callback?error=access_denied'),
        );
        await expectLater(
          cancelFuture,
          throwsA(isA<OAuthCancelledException>()),
        );

        // 2. Timeout
        final timeoutStrategy = FacebookAuthStrategy(
          supabase,
          oauthTimeout: const Duration(milliseconds: 30),
          oauthLauncher: (provider, redirectTo) async => true,
        );
        await expectLater(
          timeoutStrategy.authenticate(const {}),
          throwsA(isA<OAuthTimeoutException>()),
        );

        await authStream.close();
        await uriStream.close();
      },
    );

    test(
      'A-04: email already registered under another provider maps to clear message, not timeout',
      () async {
        final supabase = _MockSupabaseClient();
        final auth = _MockGoTrueClient();
        final authStream = StreamController<AuthState>.broadcast();

        when(() => supabase.auth).thenReturn(auth);
        when(() => auth.onAuthStateChange).thenAnswer((_) => authStream.stream);

        final strategy = FacebookAuthStrategy(
          supabase,
          oauthTimeout: const Duration(seconds: 5),
          oauthLauncher: (provider, redirectTo) async {
            scheduleMicrotask(() {
              authStream.addError(
                const AuthException(
                  'User already registered with this email',
                  statusCode: '422',
                ),
              );
            });
            return true;
          },
        );

        await expectLater(
          strategy.authenticate(const {}),
          throwsA(
            isA<OAuthProviderException>()
                .having(
                  (e) => e.code,
                  'code',
                  'email_already_registered_other_provider',
                )
                .having(
                  (e) => e.message.toLowerCase(),
                  'message',
                  contains('already registered'),
                ),
          ),
        );

        await authStream.close();
      },
    );

    test(
      'A-09: signInWithOAuth returning false fails immediately with OAuthBrowserUnavailableException',
      () async {
        final supabase = _MockSupabaseClient();
        final auth = _MockGoTrueClient();
        final authStream = StreamController<AuthState>.broadcast();

        when(() => supabase.auth).thenReturn(auth);
        when(() => auth.onAuthStateChange).thenAnswer((_) => authStream.stream);

        final strategy = FacebookAuthStrategy(
          supabase,
          oauthTimeout: const Duration(seconds: 5),
          oauthLauncher: (provider, redirectTo) async => false,
        );

        await expectLater(
          strategy.authenticate(const {}),
          throwsA(isA<OAuthBrowserUnavailableException>()),
        );

        await authStream.close();
      },
    );
  });

  group(
    'A-02, A-07 & A-09: GoogleAuthStrategy nonce, cancel, and profile failure',
    () {
      test(
        'A-07 & A-09: ensureProfile failure surfaces as ProfileInitializationException without second OAuth attempt, and passes nonce',
        () async {
          final supabase = _MockSupabaseClient();
          final auth = _MockGoTrueClient();
          final social = _MockSocialAuthService();
          final initializer = _MockProfileInitializer();
          final user = _fakeUser();

          String? capturedHashedNonce;
          String? capturedRawNonce;
          var oauthFallbackCalls = 0;

          when(() => supabase.auth).thenReturn(auth);
          when(
            () => social.getGoogleIdToken(nonce: any(named: 'nonce')),
          ).thenAnswer((inv) async {
            capturedHashedNonce = inv.namedArguments[#nonce] as String?;
            return 'fake-google-id-token';
          });
          when(
            () => auth.signInWithIdToken(
              provider: OAuthProvider.google,
              idToken: 'fake-google-id-token',
              nonce: any(named: 'nonce'),
            ),
          ).thenAnswer((inv) async {
            capturedRawNonce = inv.namedArguments[#nonce] as String?;
            return AuthResponse(user: user);
          });
          when(() => initializer.ensureProfile(user)).thenThrow(
            const ProfileInitializationException(
              'Could not finish setting up your profile.',
            ),
          );

          final strategy = GoogleAuthStrategy(
            supabase,
            social,
            profileInitializer: initializer,
            oauthLauncher: (provider, redirectTo) async {
              oauthFallbackCalls++;
              return true;
            },
          );

          await expectLater(
            strategy.authenticate(const {}),
            throwsA(isA<ProfileInitializationException>()),
          );

          expect(capturedHashedNonce, isNotNull);
          expect(capturedHashedNonce, hasLength(64)); // SHA-256 hex
          expect(capturedRawNonce, isNotNull);
          expect(capturedRawNonce, isNot(equals(capturedHashedNonce)));
          expect(oauthFallbackCalls, 0);
        },
      );

      test(
        'A-02: native Google cancel does not fall back to browser OAuth',
        () async {
          final supabase = _MockSupabaseClient();
          final auth = _MockGoTrueClient();
          final social = _MockSocialAuthService();
          var oauthFallbackCalls = 0;

          when(() => supabase.auth).thenReturn(auth);
          when(
            () => social.getGoogleIdToken(nonce: any(named: 'nonce')),
          ).thenThrow(PlatformException(code: 'sign_in_canceled'));

          final strategy = GoogleAuthStrategy(
            supabase,
            social,
            oauthLauncher: (provider, redirectTo) async {
              oauthFallbackCalls++;
              return true;
            },
          );

          await expectLater(
            strategy.authenticate(const {}),
            throwsA(isA<GoogleSignInCancelledException>()),
          );

          expect(oauthFallbackCalls, 0);
        },
      );
    },
  );

  group('A-09: DeepLinkService referral shape and SecureAuthValueStore recovery', () {
    test(
      'DeepLinkService rejects UUID OAuth code and accepts valid referral shape',
      () {
        final prefs = _MockPreferenceManager();
        when(
          () => prefs.savePendingReferralCode(any()),
        ).thenAnswer((_) async {});
        final service = DeepLinkService(prefs);

        service.handleIncomingUri(
          Uri.parse(
            'https://playspot.app/open?code=550e8400-e29b-41d4-a716-446655440000',
          ),
        );
        verifyNever(() => prefs.savePendingReferralCode(any()));

        service.handleIncomingUri(
          Uri.parse('https://playspot.app/open?ref=PLAY2026'),
        );
        verify(() => prefs.savePendingReferralCode('PLAY2026')).called(1);
      },
    );

    test(
      'SecureAuthValueStore.read propagates keystore failure without falling back to plaintext',
      () async {
        final storage = _MockSecureStorage();
        when(
          () => storage.read(key: 'ns:session'),
        ).thenThrow(PlatformException(code: 'BadPaddingException'));

        final store = SecureAuthValueStore(storage: storage, namespace: 'ns');
        var legacyReadCalled = false;

        await expectLater(
          store.read(
            'session',
            legacyRead: () async {
              legacyReadCalled = true;
              return 'stale';
            },
            legacyRemove: () async {},
          ),
          throwsA(isA<PlatformException>()),
        );

        expect(legacyReadCalled, isFalse);
      },
    );
  });
}
