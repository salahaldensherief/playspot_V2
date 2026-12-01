import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'package:playspot/art_core/utils/extensions/spacing_extensions.dart';
import 'package:playspot/art_core/widgets/layout/safe_bottom_spacer.dart';
import 'signin_cubit.dart';
import 'signin_state.dart';
import 'widgets/signin_form.dart';
import 'widgets/social_section.dart';
import 'widgets/signin_button.dart';

import 'package:playspot/art_core/widgets/notifications/game_hud_toast.dart';
import '../../../../art_core/app_strings.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/widgets/text/app_text.dart';
import '../widgets/auth_app_bar.dart';

class SignInScreen extends StatelessWidget {
  const SignInScreen({super.key});

  @override
  Widget build(BuildContext context) {
    EasyLocalization.of(context);
    return BlocListener<SignInCubit, LoginState>(
      listenWhen: (previous, current) => previous.status != current.status,
      listener: _handleStateChange,
      child: Scaffold(
        body: SingleChildScrollView(
          child: Column(
            children: [
              AuthAppBar(
                title: AppStrings.signIn.tr(),
                subTitle: AppStrings.signInSubtitle.tr(),
              ),
              SizedBox(
                height: (MediaQuery.sizeOf(context).height * 0.08).clamp(
                  24.0,
                  80.0,
                ),
              ),
              const SocialSection(),
              20.verticalSpace,
              Padding(padding: 16.horizontalPadding, child: const SignInForm()),
              20.verticalSpace,
              Padding(
                padding: 16.horizontalPadding,
                child: const SignInButton(),
              ),
              20.verticalSpace,
              AppText(
                color: PlaySpotColors.of(context).accent,
                fontWeight: FontWeight.w600,
                onTap: () => context.goNamed(RouterKeys.signUp),
                text: AppStrings.dontHaveAccount.tr(),
              ),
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
