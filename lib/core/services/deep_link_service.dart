import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:playspot/art_core/utils/app_logger.dart';
import '../cache/preference_manager.dart';

class DeepLinkService {
  /// PlaySpot referral codes are 4–24 alphanumeric/underscore/hyphen tokens
  /// and never UUIDs (which OAuth PKCE callbacks pass in `?code=`).
  static final RegExp _referralShape = RegExp(r'^[A-Za-z0-9_-]{4,24}$');
  static final RegExp _uuidShape = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  final PreferenceManager _preferenceManager;
  final Set<String> _handledUris = {};
  RouteInformationProvider? _provider;
  VoidCallback? _providerListener;

  DeepLinkService(this._preferenceManager);

  /// Q-08: Attach once to a RouteInformationProvider (or process the initial
  /// platform route URI) so referral links are handled in a dedicated listener
  /// rather than as a side effect inside GoRouter.redirect.
  void attachToRouteInformationProvider(RouteInformationProvider provider) {
    if (_provider == provider) return;
    detach();
    _provider = provider;
    void onRouteChanged() {
      try {
        handleIncomingUri(provider.value.uri);
      } on Object catch (e, stack) {
        AppLogger.error('DeepLink listener error', e, stack);
      }
    }

    _providerListener = onRouteChanged;
    provider.addListener(onRouteChanged);
    onRouteChanged();
  }

  /// Processes the initial platform route name once at startup.
  void handleInitialPlatformRoute() {
    try {
      final raw = WidgetsBinding.instance.platformDispatcher.defaultRouteName;
      if (raw.isEmpty || raw == '/') return;
      final uri = Uri.tryParse(raw);
      if (uri != null) {
        handleIncomingUri(uri);
      }
    } on Object catch (e, stack) {
      AppLogger.error('Initial deep link check failed', e, stack);
    }
  }

  void detach() {
    final provider = _provider;
    final listener = _providerListener;
    if (provider != null && listener != null) {
      provider.removeListener(listener);
    }
    _provider = null;
    _providerListener = null;
  }

  /// Processes an incoming URI at most once per unique URI string.
  bool handleIncomingUri(Uri uri) {
    final uriKey = uri.toString();
    if (_handledUris.contains(uriKey)) return false;

    // Supabase OAuth/PKCE callbacks may contain an authorization "code".
    // That credential must never be saved or logged as a referral code.
    if (uri.scheme == 'com.playspot.client' && uri.host == 'login-callback') {
      _handledUris.add(uriKey);
      return false;
    }

    final queryParams = uri.queryParameters;
    // Prefer explicit referral parameters to the legacy generic "code".
    final raw =
        queryParams['ref'] ??
        queryParams['referral'] ??
        queryParams['p_referral_code'] ??
        queryParams['code'];

    if (raw == null) return false;
    final trimmed = raw.trim();
    if (trimmed.isEmpty ||
        _uuidShape.hasMatch(trimmed) ||
        !_referralShape.hasMatch(trimmed)) {
      return false;
    }
    _handledUris.add(uriKey);
    // Do not log the incoming URL or referral value: URLs may contain tokens.
    unawaited(
      _preferenceManager.savePendingReferralCode(trimmed.toUpperCase()),
    );
    return true;
  }
}
