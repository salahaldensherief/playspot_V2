import 'dart:async';

import 'package:playspot/art_core/exceptions/app_exceptions.dart';
import 'package:playspot/art_core/utils/app_logger.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../datasources/remote/auth_profile_initializer.dart';
import '../models/user_model.dart';

/// Shared browser OAuth runner for social auth strategies (A-01, A-04, A-09).
///
/// Subscribes to `onAuthStateChange` (with `onError`) and any optional callback
/// URI stream *before* launching the external browser, checks whether the
/// browser actually opened, maps provider errors / duplicate-email conflicts /
/// cancellations / timeouts to distinct typed exceptions, and runs profile
/// initialization outside any OAuth fallback.
class SupabaseOAuthFlow {
  static const String callbackUrl = 'com.playspot.client://login-callback';
  static const Duration defaultTimeout = Duration(seconds: 30);

  const SupabaseOAuthFlow();

  static AppException mapAuthError(
    Object error, {
    required String providerLabel,
  }) {
    if (error is ProfileInitializationException) return error;
    if (error is OAuthCancelledException ||
        error is GoogleSignInCancelledException ||
        error is FacebookSignInCancelledException ||
        error is OAuthProviderException ||
        error is OAuthTimeoutException ||
        error is OAuthBrowserUnavailableException) {
      return error as AppException;
    }

    final rawMessage = error is AuthException
        ? error.message
        : error.toString();
    final rawCode = error is AuthException
        ? (error.code ?? error.statusCode ?? '')
        : '';
    final combined = '${rawMessage.toLowerCase()} ${rawCode.toLowerCase()}';

    if (combined.contains('access_denied') ||
        combined.contains('user_canceled') ||
        combined.contains('user-cancelled') ||
        combined.contains('cancelled') ||
        combined.contains('canceled')) {
      return OAuthCancelledException('$providerLabel sign in was cancelled');
    }

    if (combined.contains('already registered') ||
        combined.contains('email already') ||
        combined.contains('user_already_exists') ||
        combined.contains('identity_already_exists') ||
        combined.contains('different credential')) {
      return const OAuthProviderException(
        'This email is already registered with another sign-in method (such as Google or email). Please sign in with your original method instead.',
        code: 'email_already_registered_other_provider',
      );
    }

    final cleanMessage = rawMessage.trim().isNotEmpty
        ? rawMessage.trim()
        : '$providerLabel sign in failed';
    return OAuthProviderException(
      cleanMessage,
      code: rawCode.isNotEmpty ? rawCode : 'oauth_provider_error',
    );
  }

  static AppException? extractCallbackUriError(
    Uri uri, {
    required String providerLabel,
  }) {
    if (uri.scheme != 'com.playspot.client' || uri.host != 'login-callback') {
      return null;
    }
    final params = <String, String>{...uri.queryParameters};
    if (uri.fragment.isNotEmpty) {
      try {
        params.addAll(Uri.splitQueryString(uri.fragment));
      } on Object catch (_) {}
    }
    final err = params['error']?.trim();
    final desc = params['error_description']?.trim();
    if ((err == null || err.isEmpty) && (desc == null || desc.isEmpty)) {
      return null;
    }
    final combined = [
      if (desc != null && desc.isNotEmpty) desc,
      if (err != null && err.isNotEmpty && desc == null) err,
    ].join(': ');
    return mapAuthError(
      AuthException(combined, statusCode: err),
      providerLabel: providerLabel,
    );
  }

  Future<UserModel> run({
    required SupabaseClient supabase,
    required OAuthProvider provider,
    required String providerLabel,
    AuthProfileInitializer? profileInitializer,
    Stream<Uri>? callbackUriStream,
    Duration timeout = defaultTimeout,
    Future<bool> Function(OAuthProvider provider, String redirectTo)?
    oauthLauncher,
  }) async {
    final initializer = profileInitializer ?? AuthProfileInitializer(supabase);
    final completer = Completer<User>();
    StreamSubscription<AuthState>? authSub;
    StreamSubscription<Uri>? uriSub;

    void completeErrorOnce(Object err) {
      if (!completer.isCompleted) {
        completer.completeError(
          mapAuthError(err, providerLabel: providerLabel),
        );
      }
    }

    // Subscribe BEFORE launching the external browser so fast callbacks or
    // GoTrue error notifications are never missed or left unhandled.
    authSub = supabase.auth.onAuthStateChange.listen(
      (data) {
        if (data.event == AuthChangeEvent.signedIn && data.session != null) {
          if (!completer.isCompleted) {
            completer.complete(data.session!.user);
          }
        }
      },
      onError: (Object err, StackTrace stack) {
        AppLogger.warning('[Auth] $providerLabel OAuth stream error: $err');
        completeErrorOnce(err);
      },
    );

    if (callbackUriStream != null) {
      uriSub = callbackUriStream.listen(
        (uri) {
          final uriError = extractCallbackUriError(
            uri,
            providerLabel: providerLabel,
          );
          if (uriError != null) {
            completeErrorOnce(uriError);
          }
        },
        onError: (Object err, StackTrace stack) {
          AppLogger.warning('[Auth] $providerLabel callback URI error: $err');
        },
      );
    }

    late final User user;
    try {
      final launched = oauthLauncher != null
          ? await oauthLauncher(provider, callbackUrl)
          : await supabase.auth.signInWithOAuth(
              provider,
              redirectTo: callbackUrl,
              authScreenLaunchMode: LaunchMode.externalApplication,
            );
      if (!launched) {
        throw OAuthBrowserUnavailableException(
          'Could not open browser for $providerLabel sign in',
        );
      }

      user = await completer.future.timeout(
        timeout,
        onTimeout: () {
          throw OAuthTimeoutException(
            '$providerLabel sign in timed out. Please try again.',
          );
        },
      );
    } on AppException {
      rethrow;
    } on Object catch (e) {
      throw mapAuthError(e, providerLabel: providerLabel);
    } finally {
      await authSub.cancel();
      await uriSub?.cancel();
    }

    final isNewUser = await initializer.ensureProfile(user);
    return UserModel.fromSupabaseUser(user.toJson(), isNewUser: isNewUser);
  }
}
