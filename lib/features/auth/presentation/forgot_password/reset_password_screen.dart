import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/widgets/text_field/app_text_field.dart';
import 'package:playspot/core/utils/app_validators.dart';
import 'package:playspot/art_core/widgets/layout/safe_bottom_spacer.dart';
import 'package:playspot/art_core/widgets/notifications/game_hud_toast.dart';
import '../widgets/auth_app_bar.dart';

import 'forgot_password_cubit.dart';
import 'forgot_password_state.dart';

class ResetPasswordScreen extends StatelessWidget {
  const ResetPasswordScreen({super.key});

  @override
  Widget build(BuildContext context) {
    EasyLocalization.of(context);
    final cubit = context.read<ForgotPasswordCubit>();
    return BlocListener<ForgotPasswordCubit, ForgotPasswordState>(
      listenWhen: (previous, current) => previous.status != current.status,
      listener: (context, state) {
        if (state.status.isSuccess) {
          GameHudToast.show(
            context,
            AppStrings.passwordResetSuccess.tr(),
            type: ToastType.success,
          );
          context.goNamed(RouterKeys.signIn);
        }
        if (state.status.isFailure) {
          GameHudToast.show(
            context,
            state.errorMessage ?? AppStrings.somethingWentWrong.tr(),
            type: ToastType.error,
          );
        }
      },
      child: Scaffold(
        backgroundColor: PlaySpotColors.of(context).canvas,
        body: SafeArea(
          child: SingleChildScrollView(
            child: Form(
              key: cubit.resetFormKey,
              child: Column(
                children: [
                  AuthAppBar(
                    title: AppStrings.resetPassword.tr(),
                    subTitle: AppStrings.resetPasswordSubtitle.tr(),
                  ),
                  SizedBox(
                    height: (MediaQuery.sizeOf(context).height * 0.12).clamp(
                      24.0,
                      100.0,
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16.w),
                    child: AppTextField(
                      controller: cubit.passwordController,
                      hint: AppStrings.newPassword.tr(),
                      isPassword: true,
                      validator: AppValidators.validatePassword,
                    ),
                  ),
                  SizedBox(height: 20.h),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16.w),
                    child: AppTextField(
                      controller: cubit.confirmPasswordController,
                      hint: AppStrings.confirmPassword.tr(),
                      isPassword: true,
                      validator: (val) => AppValidators.validateConfirmPassword(
                        val,
                        cubit.passwordController.text,
                      ),
                    ),
                  ),
                  SizedBox(height: 40.h),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16.w),
                    child:
                        BlocBuilder<ForgotPasswordCubit, ForgotPasswordState>(
                          buildWhen: (previous, current) =>
                              previous.status != current.status,
                          builder: (context, state) {
                            final colors = PlaySpotColors.of(context);
                            return AppButton(
                              buttonConfig: ButtonConfig.gradient(
                                gradient: colors.primaryGradient,
                                glowColor: colors.accent,
                                borderRadius: 999,
                                width: double.infinity,
                                height: 48.h,
                              ),
                              content: ButtonContent(
                                label: AppStrings.resetPassword.tr(),
                              ),
                              behavior: TapBehavior(
                                isLoading: state.status.isLoading,
                                onTap: () {
                                  if (cubit.resetFormKey.currentState
                                          ?.validate() ??
                                      false) {
                                    cubit.resetPassword();
                                  }
                                },
                              ),
                            );
                          },
                        ),
                  ),
                  const SafeBottomSpacer(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
