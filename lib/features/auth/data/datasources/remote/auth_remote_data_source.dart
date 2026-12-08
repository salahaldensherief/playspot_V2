import 'dart:async';
import 'dart:convert';

import 'package:playspot/features/auth/domain/strategies/auth_context.dart';
import 'package:playspot/features/auth/domain/strategies/auth_strategy.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../../art_core/exceptions/app_exceptions.dart';
import '../../../../../art_core/utils/app_logger.dart';
import '../../../../../core/notifications/push_notification_service.dart';
import '../../../../../core/services/social_auth_service.dart';
import '../../../../../core/services/supabase_storage_service.dart';
import '../../models/auth_params.dart';
import '../../models/user_model.dart';

abstract class AuthRemoteSource {
  Future<UserModel> signInWithEmail({
    required String email,
    required String password,
  });

  Future<UserModel> signUpWithEmail(SignUpParams params);

  Future<UserModel> verifySignupOTP({
    required String email,
    required String otp,
    required SignUpParams params,
  });

  Future<void> resendSignupOTP(String email);

  Future<UserModel> signInWithGoogle();

  Future<UserModel> signInWithFacebook();

  Future<UserModel> completeProfile(CompleteProfileParams params);

  Future<void> signOut();

  UserModel? getCurrentUser();

  Future<void> sendPasswordResetEmail(String email);

  Future<void> verifyPasswordResetOTP({
    required String email,
    required String otp,
  });

  Future<void> resetPassword(String newPassword);

  Future<void> deleteAccount();
}

class AuthRemoteSourceImpl implements AuthRemoteSource {
  final SupabaseClient _supabase;
  final StorageService _storageService;
  final SocialAuthService _socialAuthService;
  final AuthContext _authContext;

  AuthRemoteSourceImpl(
    this._supabase,
    this._storageService,
    this._socialAuthService,
    this._authContext,
  );

  String _parseAuthExceptionMessage(AuthException e) {
    final msg = e.message;
    if (msg.contains('already registered') || msg.contains('already in use')) {
      return 'Email is already registered';
    }
    if (msg.contains('sending confirmation email') ||
        msg.contains('unexpected_failure')) {
      return 'Unable to send confirmation email. Please check your email address or try again.';
    }
    if (msg.startsWith('{') && msg.contains('"message":')) {
      try {
        final map = jsonDecode(msg) as Map<String, dynamic>;
        if (map.containsKey('message')) {
          return map['message'].toString();
        }
      } on Object catch (e) {
        AppLogger.debug('AuthRemoteDataSource JSON message parse failed: $e');
      }
    }
    return msg;
  }

  @override
  Future<UserModel> signInWithEmail({
    required String email,
    required String password,
  }) {
    return _authContext.authenticate(
      provider: AuthProviderType.email,
      credentials: {'email': email, 'password': password},
    );
  }

  @override
  Future<UserModel> signUpWithEmail(SignUpParams params) async {
    try {
      final response = await _supabase.auth.signUp(
        email: params.email,
        password: params.password,
      );
      if (response.user == null) throw const ServerException('Sign up failed');

      final userId = response.user!.id;

      // If session is null, Supabase requires email OTP verification before active login.
      if (response.session == null) {
        return UserModel(
          id: userId,
          email: params.email,
          name: params.name,
          phone: params.phone,
          isRequiresOtp: true,
        );
      }

      String? avatarUrl;
      if (params.avatarFile != null) {
        avatarUrl = await _storageService.uploadAvatar(
          userId: userId,
          file: params.avatarFile!,
        );
      }

      await _supabase.from('profiles').upsert({
        'id': userId,
        'full_name': params.name,
        'email': params.email,
        'phone': params.phone,
        'avatar_url': avatarUrl,
      });

      return UserModel.fromSupabaseUser(
        response.user!.toJson(),
        isNewUser: false,
      ).copyWith(name: params.name, phone: params.phone, avatarUrl: avatarUrl);
    } on AuthException catch (e) {
      if (e.message.contains('already registered') ||
          e.message.contains('already in use')) {
        throw const EmailAlreadyInUseException();
      }
      throw AppException(_parseAuthExceptionMessage(e), code: e.statusCode);
    } on Object catch (e) {
      throw AppException(e.toString());
    }
  }

  @override
  Future<UserModel> verifySignupOTP({
    required String email,
    required String otp,
    required SignUpParams params,
  }) async {
    try {
      final response = await _supabase.auth.verifyOTP(
        email: email,
        token: otp,
        type: OtpType.signup,
      );
      final user = response.user ?? _supabase.auth.currentUser;
      if (user == null) throw const ServerException('OTP Verification failed');

      final userId = user.id;
      String? avatarUrl;
      if (params.avatarFile != null) {
        avatarUrl = await _storageService.uploadAvatar(
          userId: userId,
          file: params.avatarFile!,
        );
      }

      await _supabase.from('profiles').upsert({
        'id': userId,
        'full_name': params.name,
        'email': params.email,
        'phone': params.phone,
        'avatar_url': avatarUrl,
      });

      return UserModel.fromSupabaseUser(
        user.toJson(),
        isNewUser: false,
      ).copyWith(name: params.name, phone: params.phone, avatarUrl: avatarUrl);
    } on AuthException catch (e) {
      throw AppException(_parseAuthExceptionMessage(e), code: e.statusCode);
    } on Object catch (e) {
      throw AppException(e.toString());
    }
  }

  @override
  Future<void> resendSignupOTP(String email) async {
    try {
      await _supabase.auth.resend(type: OtpType.signup, email: email);
    } on AuthException catch (e) {
      throw AppException(_parseAuthExceptionMessage(e), code: e.statusCode);
    } on Object catch (e) {
      throw AppException(e.toString());
    }
  }

  @override
  Future<UserModel> signInWithGoogle() {
    return _authContext.authenticate(provider: AuthProviderType.google);
  }

  @override
  Future<UserModel> signInWithFacebook() {
    return _authContext.authenticate(provider: AuthProviderType.facebook);
  }

  @override
  Future<UserModel> completeProfile(CompleteProfileParams params) async {
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) throw const UserNotFoundException();
      final userId = params.userId.isNotEmpty ? params.userId : user.id;

      String? avatarUrl;
      if (params.avatarFile != null) {
        avatarUrl = await _storageService.uploadAvatar(
          userId: userId,
          file: params.avatarFile!,
        );
      }

      final metadata = user.userMetadata ?? {};
      final fullName =
          metadata['full_name'] ??
          metadata['name'] ??
          user.email?.split('@').first ??
          '';

      final currentAvatarUrl =
          metadata['avatar_url'] as String? ?? metadata['picture'] as String?;
      final finalAvatarUrl = avatarUrl ?? currentAvatarUrl;

      // Save profile to profiles table - throw if saving fails
      await _supabase.from('profiles').upsert({
        'id': userId,
        'full_name': fullName,
        'email': user.email,
        'phone': params.phone,
        'avatar_url': ?finalAvatarUrl,
      });

      try {
        await _supabase.auth.updateUser(
          UserAttributes(
            data: {'phone': params.phone, 'avatar_url': ?finalAvatarUrl},
          ),
        );
      } on Object catch (e) {
        AppLogger.debug('[Auth] Error updating Auth user metadata: $e');
      }

      final updatedUser = UserModel.fromSupabaseUser(user.toJson()).copyWith(
        id: userId,
        phone: params.phone,
        avatarUrl: finalAvatarUrl,
        isNewUser: false,
      );

      return updatedUser;
    } on AppException {
      rethrow;
    } on Object catch (e) {
      throw AppException(e.toString());
    }
  }

  @override
  Future<void> signOut() async {
    // N-11: Clear the server-side device token while still authenticated
    try {
      final currentToken = await PushNotificationService.instance.getToken();
      await _supabase.rpc(
        'clear_my_fcm_token',
        params: {'p_token': currentToken},
      );
    } on Object catch (e) {
      AppLogger.debug('[Auth] signOut clear_my_fcm_token failed: $e');
    }

    Object? remoteSignOutError;
    try {
      await _supabase.auth.signOut();
    } on Object catch (e) {
      remoteSignOutError = e;
    }

    try {
      await PushNotificationService.instance.deleteToken();
    } on Object catch (e) {
      AppLogger.debug('[Auth] signOut deleteToken failed: $e');
    }
    try {
      PushNotificationService.instance.dispose();
    } on Object catch (e) {
      AppLogger.debug('[Auth] signOut push dispose failed: $e');
    }
    try {
      await _socialAuthService.googleSignOut();
    } on Object catch (e) {
      AppLogger.debug('[Auth] signOut googleSignOut failed: $e');
    }
    try {
      await _socialAuthService.facebookSignOut();
    } on Object catch (e) {
      AppLogger.debug('[Auth] signOut facebookSignOut failed: $e');
    }

    if (remoteSignOutError != null) {
      throw AppException(remoteSignOutError.toString());
    }
  }

  @override
  UserModel? getCurrentUser() {
    final user = _supabase.auth.currentUser;
    if (user == null) return null;
    return UserModel.fromSupabaseUser(user.toJson());
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      final cleanEmail = email.trim();
      await _supabase.auth.resetPasswordForEmail(cleanEmail);
      AppLogger.debug(' [Auth] Password reset email request sent successfully');
    } on AuthException catch (e, stackTrace) {
      AppLogger.debug(
        ' [Auth] AuthException sending reset email: ${e.message} (code: ${e.code}, status: ${e.statusCode})',
      );
      AppLogger.debug('stack: $stackTrace');
      String msg = e.message;
      if (e.message.contains('unexpected_failure') ||
          e.message.contains('Error sending recovery email')) {
        msg =
            'Failed to send recovery email. Please check your Supabase SMTP configuration or rate limit.';
      }
      throw AppException(msg, code: e.statusCode);
    } on Object catch (e, stackTrace) {
      AppLogger.debug(' [Auth] Unexpected error sending reset email: $e');
      AppLogger.debug('stack: $stackTrace');
      throw AppException(
        'An unexpected error occurred while sending the code.',
      );
    }
  }

  @override
  Future<void> verifyPasswordResetOTP({
    required String email,
    required String otp,
  }) async {
    try {
      AppLogger.debug(' [Auth] Verifying recovery OTP for: $email');
      await _supabase.auth.verifyOTP(
        email: email,
        token: otp,
        type: OtpType.recovery,
      );
    } on AuthException catch (e) {
      AppLogger.debug(' [Auth] AuthException verifying OTP: ${e.message}');
      throw AppException(e.message, code: e.statusCode);
    } on Object catch (e) {
      AppLogger.debug(' [Auth] Unexpected error verifying OTP: $e');
      throw AppException('Invalid or expired code.');
    }
  }

  @override
  Future<void> resetPassword(String newPassword) async {
    try {
      await _supabase.auth.updateUser(UserAttributes(password: newPassword));
    } on AuthException catch (e) {
      throw AppException(e.message, code: e.statusCode);
    } on Object catch (e) {
      throw AppException(e.toString());
    }
  }

  @override
  Future<void> deleteAccount() async {
    try {
      AppLogger.debug(' [Auth] Calling delete-account Edge Function...');
      final response = await _supabase.functions.invoke('delete-account');
      if (response.status < 200 ||
          response.status >= 300 ||
          response.data is! Map ||
          response.data['success'] != true) {
        throw const AppException(
          'Account deletion was not confirmed. Please try again.',
        );
      }
      AppLogger.debug(' [Auth] Account deletion executed successfully.');
      await signOut();
      AppLogger.debug(' [Auth] Signed out after deletion.');
    } on AuthException catch (e) {
      AppLogger.debug(' [Auth] AuthException during deletion: ${e.message}');
      throw AppException(e.message, code: e.statusCode);
    } on Object catch (e) {
      AppLogger.debug(' [Auth] Unexpected error during deletion: $e');
      throw AppException(e.toString());
    }
  }
}
