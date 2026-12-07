import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:playspot/art_core/exceptions/app_exceptions.dart';
import 'package:playspot/art_core/utils/app_logger.dart';
import 'package:playspot/core/services/social_auth_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/strategies/auth_strategy.dart';
import '../datasources/remote/auth_profile_initializer.dart';
import '../models/user_model.dart';
import 'supabase_oauth_flow.dart';

class GoogleAuthStrategy implements AuthStrategy {
  final SupabaseClient _supabase;
  final SocialAuthService _socialAuthService;
  final AuthProfileInitializer? _profileInitializer;
  final SupabaseOAuthFlow _oauthFlow;
  final Stream<Uri>? _callbackUriStream;
  final Duration _oauthTimeout;
  final Future<bool> Function(OAuthProvider provider, String redirectTo)?
  _oauthLauncher;

  GoogleAuthStrategy(
    this._supabase,
    this._socialAuthService, {
    AuthProfileInitializer? profileInitializer,
    SupabaseOAuthFlow oauthFlow = const SupabaseOAuthFlow(),
    Stream<Uri>? callbackUriStream,
    Duration oauthTimeout = SupabaseOAuthFlow.defaultTimeout,
    Future<bool> Function(OAuthProvider provider, String redirectTo)?
    oauthLauncher,
  }) : _profileInitializer = profileInitializer,
       _oauthFlow = oauthFlow,
       _callbackUriStream = callbackUriStream,
       _oauthTimeout = oauthTimeout,
       _oauthLauncher = oauthLauncher;

  @override
  AuthProviderType get providerType => AuthProviderType.google;

  static String _generateRawNonce([int length = 32]) {
    const charset =
        '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final random = Random.secure();
    return List.generate(
      length,
      (_) => charset[random.nextInt(charset.length)],
    ).join();
  }

  static bool _isCancellationError(Object error) {
    final s = error.toString().toLowerCase();
    return s.contains('user_canceled') ||
        s.contains('user-cancelled') ||
        s.contains('sign_in_canceled') ||
        (s.contains('canceled') &&
            !s.contains('[16]') &&
            !s.contains('reauth')) ||
        s.contains('cancelled');
  }

  static bool _shouldFallbackToBrowser(Object error) {
    if (error is MissingPluginException || error is UnsupportedError) {
      return true;
    }
    if (error is PlatformException) {
      final code = error.code.toLowerCase();
      if (code == 'sign_in_canceled' ||
          code == 'canceled' ||
          code == 'cancelled') {
        return false;
      }
      if (code == 'network_error') return false;
      return code == 'sign_in_failed' ||
          code == 'developer_error' ||
          code == 'play_services_unavailable';
    }
    final msg = error.toString().toLowerCase();
    return msg.contains('apiexception: 10') ||
        msg.contains('play services') ||
        msg.contains('could not get id token') ||
        msg.contains('developer_error');
  }

  @override
  Future<UserModel> authenticate(Map<String, dynamic> credentials) async {
    late final User user;
    try {
      final rawNonce = _generateRawNonce();
      final hashedNonce = sha256.convert(utf8.encode(rawNonce)).toString();
      final idToken = await _socialAuthService.getGoogleIdToken(
        nonce: hashedNonce,
      );
      if (idToken == null) throw const GoogleSignInCancelledException();

      final response = await _supabase.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
        nonce: rawNonce,
      );

      if (response.user == null) throw const ServerException('Sign in failed');

      user = response.user!;
    } on GoogleSignInCancelledException {
      rethrow;
    } on ProfileInitializationException {
      rethrow;
    } on AuthException catch (e) {
      throw SupabaseOAuthFlow.mapAuthError(e, providerLabel: 'Google');
    } on SocketException {
      throw const NetworkException();
    } on NetworkException {
      rethrow;
    } on Object catch (e) {
      if (_isCancellationError(e)) {
        throw const GoogleSignInCancelledException();
      }
      final code = e is PlatformException ? e.code : e.runtimeType.toString();
      AppLogger.warning('[Auth] Native Google Sign-In error (code=$code): $e');
      if (!_shouldFallbackToBrowser(e)) {
        throw SupabaseOAuthFlow.mapAuthError(e, providerLabel: 'Google');
      }
      return await _oauthFlow.run(
        supabase: _supabase,
        provider: OAuthProvider.google,
        providerLabel: 'Google',
        profileInitializer: _profileInitializer,
        callbackUriStream: _callbackUriStream,
        timeout: _oauthTimeout,
        oauthLauncher: _oauthLauncher,
      );
    }

    final initializer =
        _profileInitializer ?? AuthProfileInitializer(_supabase);
    final isNewUser = await initializer.ensureProfile(user);
    return UserModel.fromSupabaseUser(user.toJson(), isNewUser: isNewUser);
  }
}
