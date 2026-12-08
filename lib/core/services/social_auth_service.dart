import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import '../../art_core/utils/app_logger.dart';

abstract class SocialAuthService {
  Future<String?> getGoogleIdToken({String? nonce});
  Future<void> facebookSignOut();
  Future<void> googleSignOut();
}

class SocialAuthServiceImpl implements SocialAuthService {
  static const String _serverClientId =
      '1070210806389-2a4mcuu9f2hdrvj82oemg06ftd2fbacd.apps.googleusercontent.com';

  String? _initializedNonce;
  bool _isInitialized = false;

  Future<void> _ensureInitialized({String? nonce}) async {
    if (!_isInitialized || _initializedNonce != nonce) {
      try {
        AppLogger.debug(
          '[SocialAuth] Initializing GoogleSignIn.instance with serverClientId...',
        );
        await GoogleSignIn.instance.initialize(
          serverClientId: _serverClientId,
          nonce: nonce,
        );
        _isInitialized = true;
        _initializedNonce = nonce;
      } on Object catch (e, st) {
        AppLogger.error(
          '[SocialAuth] GoogleSignIn initialize exception',
          e,
          st,
        );
      }
    }
  }

  @override
  Future<String?> getGoogleIdToken({String? nonce}) async {
    try {
      AppLogger.debug('[SocialAuth] Starting Google Sign-In...');

      await _ensureInitialized(nonce: nonce);

      final GoogleSignInAccount googleUser = await GoogleSignIn.instance
          .authenticate();

      AppLogger.debug('[SocialAuth] User signed in: ${googleUser.email}');

      final googleAuth = googleUser.authentication;

      if (googleAuth.idToken == null) {
        AppLogger.warning(
          '[SocialAuth] FAILED: ID Token is null. Check Web Client ID (_serverClientId) and SHA-1 fingerprint in Google Cloud Console.',
        );
        throw Exception('Could not get ID Token from Google');
      }

      return googleAuth.idToken;
    } on Object catch (e, st) {
      AppLogger.error('[SocialAuth] Google Sign-in Error', e, st);
      final errStr = e.toString().toLowerCase();
      if (errStr.contains('user_canceled') ||
          errStr.contains('user-cancelled') ||
          (errStr.contains('canceled') &&
              !errStr.contains('[16]') &&
              !errStr.contains('reauth'))) {
        return null;
      }
      rethrow;
    }
  }

  @override
  Future<void> googleSignOut() async {
    try {
      await GoogleSignIn.instance.signOut();
    } on Object catch (e) {
      AppLogger.debug('SocialAuthService.googleSignOut failed: $e');
    }
  }

  @override
  Future<void> facebookSignOut() async {
    try {
      await FacebookAuth.instance.logOut();
    } on Object catch (e) {
      AppLogger.debug('SocialAuthService.facebookSignOut failed: $e');
    }
  }
}
