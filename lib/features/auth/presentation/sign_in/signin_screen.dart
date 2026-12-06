import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'package:playspot/art_core/widgets/animations/play_spot_entrance.dart';
import 'package:playspot/art_core/widgets/cards/play_spot_surface_card.dart';
import 'package:playspot/art_core/widgets/layout/safe_bottom_spacer.dart';
import 'package:playspot/art_core/widgets/notifications/game_hud_toast.dart';

import '../../../../art_core/app_strings.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/widgets/text/app_text.dart';
import '../widgets/auth_app_bar.dart';
import 'signin_cubit.dart';
import 'signin_state.dart';
import 'widgets/signin_button.dart';
import 'widgets/signin_form.dart';
import 'widgets/social_section.dart';

class SignInScreen extends StatelessWidget {
  const SignInScreen({super.key});

  @override
  Widget build(BuildContext context) {
    EasyLocalization.of(context);
    final colors = PlaySpotColors.of(context);
    return BlocListener<SignInCubit, LoginState>(
      listenWhen: (previous, current) => previous.status != current.status,
      listener: _handleStateChange,
      child: Scaffold(
        backgroundColor: colors.canvas,
        body: SingleChildScrollView(
          child: Column(
            children: [
              AuthAppBar(
                title: AppStrings.signIn.tr(),
                subTitle: AppStrings.signInSubtitle.tr(),
              ),
              SizedBox(height: 18.h),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.w),
                child: PlaySpotEntrance(
                  index: 1,
                  child: PlaySpotSurfaceCard(
                    borderRadius: 22,
                    padding: EdgeInsets.all(18.w),
                    child: Column(
                      children: [
                        const SocialSection(),
                        SizedBox(height: 16.h),
                        const SignInForm(),
                        SizedBox(height: 18.h),
                        const SignInButton(),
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
                  onTap: () => context.goNamed(RouterKeys.signUp),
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
                      text: AppStrings.dontHaveAccount.tr(),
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

  void _handleStateChange(BuildContext context, LoginState state) {
    if (state.status.isSuccessSocial || state.params.isNewUser) {
      context.goNamed(RouterKeys.completeProfile, extra: state.params);
      return;
    }
    if (state.status.isSuccess) {
      context.goNamed(RouterKeys.home);
      return;
    }
    if (state.status.isFailure) {
      GameHudToast.show(
        context,
        state.errorMessage ?? AppStrings.somethingWentWrong.tr(),
        type: ToastType.error,
      );
    }
  }
}
