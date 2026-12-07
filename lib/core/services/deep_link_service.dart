import '../cache/preference_manager.dart';

class DeepLinkService {
  /// PlaySpot referral codes are 4–24 alphanumeric/underscore/hyphen tokens
  /// and never UUIDs (which OAuth PKCE callbacks pass in `?code=`).
  static final RegExp _referralShape = RegExp(r'^[A-Za-z0-9_-]{4,24}$');
  static final RegExp _uuidShape = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  final PreferenceManager _preferenceManager;
  DeepLinkService(this._preferenceManager);

  void handleIncomingUri(Uri uri) {
    // Supabase OAuth/PKCE callbacks may contain an authorization "code".
    // That credential must never be saved or logged as a referral code.
    if (uri.scheme == 'com.playspot.client' && uri.host == 'login-callback') {
      return;
    }

    final queryParams = uri.queryParameters;
    // Prefer explicit referral parameters to the legacy generic "code".
    final raw =
        queryParams['ref'] ??
        queryParams['referral'] ??
        queryParams['p_referral_code'] ??
        queryParams['code'];

    if (raw == null) return;
    final trimmed = raw.trim();
    if (trimmed.isEmpty ||
        _uuidShape.hasMatch(trimmed) ||
        !_referralShape.hasMatch(trimmed)) {
      return;
    }
    // Do not log the incoming URL or referral value: URLs may contain tokens.
    _preferenceManager.savePendingReferralCode(trimmed.toUpperCase());
  }
}
