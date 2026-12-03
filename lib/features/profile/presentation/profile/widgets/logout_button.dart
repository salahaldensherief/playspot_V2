import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/widgets/layout/app_dialog.dart';
import '../profile_cubit.dart';
import '../profile_state.dart';

class LogoutButton extends StatelessWidget {
  const LogoutButton({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProfileCubit, ProfileState>(
      buildWhen: (previous, current) => previous.status != current.status,
      builder: (context, state) {
        final colors = PlaySpotColors.of(context);
        final isLoggingOut = state.status == ProfileStatus.loggingOut;
        return AppButton(
          content: ButtonContent(
            label: AppStrings.logOut.tr(),
            icon: Icon(
              TablerIcons.logout,
              color: colors.danger,
              size: 19.sp,
            ),
          ),
          behavior: ButtonBehavior.tap(
            isEnabled: !isLoggingOut,
            isLoading: isLoggingOut,
            onTap: () => _showLogoutConfirmation(context),
          ),
          buttonConfig: ButtonConfig(
            height: 48.h,
            width: double.infinity,
            backgroundColor: colors.dangerSoft,
            borderColor: colors.danger.withValues(alpha: 0.25),
            borderRadius: 999,
            textStyle: TextStyle(
              color: colors.danger,
              fontSize: 14.5.sp,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
      },
    );
  }

  void _showLogoutConfirmation(BuildContext context) {
    AppDialog.show(
      context,
      type: AppDialogType.confirm,
      title: AppStrings.logOut,
      description: AppStrings.logoutConfirmation,
      confirmText: AppStrings.logOut,
      cancelText: AppStrings.cancel,
      onConfirm: () {
        context.read<ProfileCubit>().logout();
      },
    );
  }
}
