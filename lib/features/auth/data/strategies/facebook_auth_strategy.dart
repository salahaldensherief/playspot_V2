import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/strategies/auth_strategy.dart';
import '../datasources/remote/auth_profile_initializer.dart';
import '../models/user_model.dart';
import 'supabase_oauth_flow.dart';

class FacebookAuthStrategy implements AuthStrategy {
  final SupabaseClient _supabase;
  final AuthProfileInitializer? _profileInitializer;
  final SupabaseOAuthFlow _oauthFlow;
  final Stream<Uri>? _callbackUriStream;
  final Duration _oauthTimeout;
  final Future<bool> Function(OAuthProvider provider, String redirectTo)?
  _oauthLauncher;

  FacebookAuthStrategy(
    this._supabase, {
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
  AuthProviderType get providerType => AuthProviderType.facebook;

  @override
  Future<UserModel> authenticate(Map<String, dynamic> credentials) {
    return _oauthFlow.run(
      supabase: _supabase,
      provider: OAuthProvider.facebook,
      providerLabel: 'Facebook',
      profileInitializer: _profileInitializer,
      callbackUriStream: _callbackUriStream,
      timeout: _oauthTimeout,
      oauthLauncher: _oauthLauncher,
    );
  }
}
