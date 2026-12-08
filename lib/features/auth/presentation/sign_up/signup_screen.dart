import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'package:playspot/art_core/widgets/animations/play_spot_entrance.dart';
import 'package:playspot/art_core/widgets/avatar_picker/avatar_picker_widget.dart';
import 'package:playspot/art_core/widgets/cards/play_spot_surface_card.dart';
import 'package:playspot/art_core/widgets/layout/safe_bottom_spacer.dart';
import 'package:playspot/art_core/widgets/notifications/game_hud_toast.dart';

import '../../../../art_core/app_strings.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/widgets/text/app_text.dart';
import '../widgets/auth_app_bar.dart';
import 'signup_cubit.dart';
import 'signup_state.dart';
import 'widgets/signup_button.dart';
import 'widgets/signup_form.dart';
import 'widgets/signup_social_section.dart';

class SignUpScreen extends StatelessWidget {
  const SignUpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    EasyLocalization.of(context);
    final colors = PlaySpotColors.of(context);
    return BlocListener<SignupCubit, SignupState>(
      listenWhen: (previous, current) => previous.status != current.status,
      listener: _handleStateChange,
      child: Scaffold(
        backgroundColor: colors.canvas,
        body: SingleChildScrollView(
          child: Column(
            children: [
              AuthAppBar(
                title: AppStrings.createAnAcc.tr(),
                subTitle: AppStrings.signUpSubtitle.tr(),
              ),
              SizedBox(height: 16.h),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.w),
                child: PlaySpotEntrance(
                  index: 1,
                  child: PlaySpotSurfaceCard(
                    borderRadius: 22,
                    padding: EdgeInsets.all(16.w),
                    child: Column(
                      children: [
                        const SignupSocialSection(),
                        SizedBox(height: 14.h),
                        BlocSelector<SignupCubit, SignupState, String?>(
                          selector: (state) => state.params.avatarUrl,
                          builder: (context, _) {
                            final cubit = context.read<SignupCubit>();
                            return AvatarPickerWidget(
                              avatarFile: cubit.avatarFile,
                              onTap: cubit.pickAvatar,
                            );
                          },
                        ),
                        SizedBox(height: 14.h),
                        SignUpForm(cubit: context.read<SignupCubit>()),
                        SizedBox(height: 16.h),
                        const SignupButton(),
                      ],
                    ),
                  ),
                ),
              ),
              SizedBox(height: 16.h),
              PlaySpotEntrance(
                index: 2,
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => context.goNamed(RouterKeys.signIn),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: 16.w,
                      vertical: 12.h,
                    ),
                    child: AppText(
                      color: colors.isDark
                          ? colors.secondaryAccent
                          : colors.accent,
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w700,
                      text: AppStrings.alreadyHaveAccount.tr(),
                    ),
                  ),
                ),
              ),
              SizedBox(height: 16.h),
              const SafeBottomSpacer(),
            ],
          ),
        ),
      ),
    );
  }

  void _handleStateChange(BuildContext context, SignupState state) {
    if (state.status == SignupStatus.requiresOtp) {
      GameHudToast.show(
        context,
        AppStrings.accountCreatedVerifyEmail.tr(),
        type: ToastType.info,
      );
      context.goNamed(RouterKeys.verifySignupOTP);
      return;
    }

    if (state.status == SignupStatus.successSocial || state.params.isNewUser) {
      context.goNamed(RouterKeys.completeProfile, extra: state.params);
      return;
    }

    if (state.status == SignupStatus.success) {
      context.goNamed(RouterKeys.home);
      return;
    }

    if (state.status == SignupStatus.failure) {
      GameHudToast.show(
        context,
        state.errorMessage ?? AppStrings.somethingWentWrong.tr(),
        type: ToastType.error,
      );
    }
  }
}
