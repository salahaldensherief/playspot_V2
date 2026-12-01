import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/layout/app_dialog.dart';
import 'package:playspot/art_core/widgets/layout/app_loader.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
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
        return GestureDetector(
          onTap: isLoggingOut ? null : () => _showLogoutConfirmation(context),
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(vertical: 16.h),
            decoration: BoxDecoration(
              color: colors.isDark ? Colors.transparent : colors.dangerSoft,
              borderRadius: BorderRadius.circular(20.r),
              border: Border.all(
                color: colors.danger.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (isLoggingOut)
                  SizedBox(
                    width: 20.w,
                    height: 20.w,
                    child: AppLoader(
                      size: 20,
                      strokeWidth: 2,
                      color: colors.danger,
                    ),
                  )
                else ...[
                  Icon(
                    TablerIcons.logout,
                    color: colors.danger,
                    size: 22.sp,
                  ),
                  SizedBox(width: 12.w),
                  AppText(
                    text: AppStrings.logOut.tr(),
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                    color: colors.danger,
                  ),
                ],
              ],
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
