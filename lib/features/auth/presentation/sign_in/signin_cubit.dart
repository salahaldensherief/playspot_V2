import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:playspot/core/di.dart';
import 'package:playspot/features/auth/data/services/post_auth_location_sync.dart';
import 'package:playspot/features/profile/presentation/profile/profile_cubit.dart';
import 'signin_state.dart';

import '../../domain/repositories/auth_repository.dart';
import 'package:playspot/features/profile/domain/repositories/profile_repository.dart';
import '../../../../core/notifications/push_notification_service.dart';
import '../../../../core/config/local_acceptance.dart';

class SignInCubit extends Cubit<LoginState> {
  final AuthRepository _authRepository;
  final ProfileRepository _profileRepository;

  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final GlobalKey<FormState> formKey = GlobalKey<FormState>();

  SignInCubit(this._authRepository, this._profileRepository)
    : super(LoginState.init());

  Future<void> _onLoginSuccess() async {
    if (!localAcceptance) {
      final token = await PushNotificationService.instance.getToken();
      if (token != null) {
        await _profileRepository.updateFcmToken(token);
      }
    }
    await sl<ProfileCubit>().claimPendingReferralCode();
    if (!localAcceptance) {
      unawaited(PostAuthLocationSync.run(_profileRepository, label: 'login'));
    }
  }

  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    if (isClosed) return;
    emit(state.copyWith(status: LoginStatus.loading));

    final result = await _authRepository.signInWithEmail(
      email: email,
      password: password,
    );

    if (isClosed) return;

    await result.fold<Future<void>>(
      (failure) async {
        if (!isClosed) {
          emit(
            state.copyWith(
              status: LoginStatus.failure,
              errorMessage: failure.message,
            ),
          );
        }
      },
      (user) async {
        if (!user.isNewUser) await _onLoginSuccess();
        if (!isClosed) {
          emit(
            state.copyWith(
              status: user.isNewUser
                  ? LoginStatus.successSocial
                  : LoginStatus.success,
              params: user,
            ),
          );
        }
      },
    );
  }

  Future<void> signInWithGoogle() async {
    if (isClosed) return;
    emit(state.copyWith(status: LoginStatus.loading));

    final result = await _authRepository.signInWithGoogle();

    if (isClosed) return;

    await result.fold<Future<void>>(
      (failure) async {
        if (isClosed) return;
        final lower = failure.message.toLowerCase();
        if (lower.contains('cancelled') ||
            lower.contains('canceled') ||
            failure.message.contains('GoogleSignInCancelledException')) {
          emit(state.copyWith(status: LoginStatus.initial));
        } else {
          emit(
            state.copyWith(
              status: LoginStatus.failure,
              errorMessage: failure.message,
            ),
          );
        }
      },
      (user) async {
        if (!user.isNewUser) await _onLoginSuccess();
        if (!isClosed) {
          emit(
            state.copyWith(
              status: user.isNewUser
                  ? LoginStatus.successSocial
                  : LoginStatus.success,
              params: user,
            ),
          );
        }
      },
    );
  }

  Future<void> signInWithFacebook() async {
    if (isClosed) return;
    emit(state.copyWith(status: LoginStatus.loading));

    final result = await _authRepository.signInWithFacebook();

    if (isClosed) return;

    await result.fold<Future<void>>(
      (failure) async {
        if (isClosed) return;
        final lower = failure.message.toLowerCase();
        if (lower.contains('cancelled') || lower.contains('canceled')) {
          emit(state.copyWith(status: LoginStatus.initial));
        } else {
          emit(
            state.copyWith(
              status: LoginStatus.failure,
              errorMessage: failure.message,
            ),
          );
        }
      },
      (user) async {
        if (!user.isNewUser) await _onLoginSuccess();
        if (!isClosed) {
          emit(
            state.copyWith(
              status: user.isNewUser
                  ? LoginStatus.successSocial
                  : LoginStatus.success,
              params: user,
            ),
          );
        }
      },
    );
  }

  void reset() {
    if (!isClosed) emit(LoginState.init());
  }

  @override
  Future<void> close() {
    emailController.dispose();
    passwordController.dispose();
    return super.close();
  }
}
