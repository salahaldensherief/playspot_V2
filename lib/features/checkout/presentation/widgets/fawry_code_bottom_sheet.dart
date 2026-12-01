import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_icons.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/widgets/cards/play_spot_surface_card.dart';
import 'package:playspot/art_core/widgets/notifications/game_hud_toast.dart';
import 'package:playspot/art_core/widgets/svg_icon/play_spot_svg_icon.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';

class FawryCodeBottomSheet extends StatelessWidget {
  final String fawryCode;
  final double amount;
  final VoidCallback onDone;

  const FawryCodeBottomSheet({
    super.key,
    required this.fawryCode,
    required this.amount,
    required this.onDone,
  });

  static Future<void> show({
    required BuildContext context,
    required String fawryCode,
    required double amount,
    required VoidCallback onDone,
  }) {
    final colors = PlaySpotColors.of(context);
    return showModalBottomSheet(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
      ),
      builder: (_) => FawryCodeBottomSheet(
        fawryCode: fawryCode,
        amount: amount,
        onDone: onDone,
      ),
    );
  }

  void _copyCode(BuildContext context) {
    Clipboard.setData(ClipboardData(text: fawryCode));
    HapticFeedback.lightImpact();
    GameHudToast.show(
      context,
      AppStrings.codeCopied.tr(),
      type: ToastType.success,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Container(
      padding: EdgeInsets.all(24.w),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: EdgeInsets.all(12.w),
            decoration: BoxDecoration(
              color: colors.warningSoft,
              shape: BoxShape.circle,
            ),
            child: PlaySpotSvgIcon(
              PlaySpotIcons.walletPay,
              size: 38.sp,
            ),
          ),
          SizedBox(height: 12.h),
          AppText(
            text: AppStrings.fawryPaymentTitle.tr(),
            fontSize: 20.sp,
            fontWeight: FontWeight.bold,
            color: colors.ink,
          ),
          SizedBox(height: 20.h),
          PlaySpotSurfaceCard(
            borderRadius: 20,
            padding: EdgeInsets.all(20.w),
            backgroundColor: colors.surfaceSunken,
            elevated: false,
            child: Column(
              children: [
                AppText(
                  text: AppStrings.fawryCodeLabel.tr(),
                  fontSize: 12.sp,
                  color: colors.inkSecondary,
                ),
                SizedBox(height: 8.h),
                AppText(
                  text: fawryCode,
                  fontSize: 28.sp,
                  fontWeight: FontWeight.w900,
                  color: colors.accent,
                  letterSpacing: 3,
                ),
                SizedBox(height: 16.h),
                AppButton(
                  content: ButtonContent(
                    label: AppStrings.copyCode.tr(),
                    icon: Icon(
                      TablerIcons.copy,
                      size: 16.sp,
                      color: colors.accent,
                    ),
                  ),
                  buttonConfig: ButtonConfig(
                    height: 40.h,
                    backgroundColor: colors.accentSoft,
                    borderColor: colors.accent.withValues(alpha: 0.3),
                    borderRadius: 10.r,
                    textStyle: TextStyle(
                      color: colors.accent,
                      fontSize: 13.sp,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  behavior: ButtonBehavior.tap(
                    onTap: () => _copyCode(context),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 16.h),
          Container(
            padding: EdgeInsets.all(12.w),
            decoration: BoxDecoration(
              color: colors.warningSoft,
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(
                color: colors.warning.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, color: colors.warning, size: 20.sp),
                SizedBox(width: 10.w),
                Expanded(
                  child: AppText(
                    text: AppStrings.fawryInstructions.tr(),
                    fontSize: 12.sp,
                    color: colors.inkSecondary,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 24.h),
          AppButton(
            content: ButtonContent(label: AppStrings.viewMyBookings.tr()),
            buttonConfig: ButtonConfig(
              height: 50.h,
              gradient: colors.primaryGradient,
              borderRadius: 14.r,
            ),
            behavior: ButtonBehavior.tap(
              onTap: () {
                Navigator.pop(context);
                onDone();
              },
            ),
          ),
          SizedBox(height: 16.h),
        ],
      ),
    );
  }
}
