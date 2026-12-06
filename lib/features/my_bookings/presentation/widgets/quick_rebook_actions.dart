import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';

class QuickRebookActions extends StatelessWidget {
  final bool canCheckout;
  final VoidCallback onCheckout;
  final VoidCallback onCustomize;

  const QuickRebookActions({
    super.key,
    required this.canCheckout,
    required this.onCheckout,
    required this.onCustomize,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Column(
      children: [
        Container(
          padding: EdgeInsets.all(14.w),
          decoration: BoxDecoration(
            color: colors.accentSoft,
            borderRadius: BorderRadius.circular(18.r),
            border: Border.all(
              color: colors.accent.withValues(alpha: 0.3),
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.verified_user_outlined,
                color: colors.accent,
                size: 18.sp,
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: AppText(
                  text: AppStrings.quickRebookPricingAtCheckout.tr(),
                  fontSize: 12.sp,
                  color: colors.inkSecondary,
                  overflow: TextOverflow.visible,
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 20.h),
        AppButton(
          content: ButtonContent(
            label: AppStrings.instantCheckout.tr(),
            icon: Icon(
              Icons.flash_on_rounded,
              color: canCheckout ? colors.onAccent : colors.inkMuted,
              size: 18.sp,
            ),
          ),
          buttonConfig: ButtonConfig(
            height: 48.h,
            gradient: canCheckout ? colors.primaryGradient : null,
            backgroundColor: colors.surfaceSubtle,
            borderRadius: 999,
            textStyle: TextStyle(
              color: canCheckout ? colors.onAccent : colors.inkMuted,
              fontSize: 14.sp,
              fontWeight: FontWeight.w700,
            ),
          ),
          behavior: ButtonBehavior.tap(
            isEnabled: canCheckout,
            onTap: canCheckout ? onCheckout : null,
          ),
        ),
        SizedBox(height: 10.h),
        AppButton(
          content: ButtonContent(label: AppStrings.quickRebookCustomize.tr()),
          buttonConfig: ButtonConfig(
            height: 46.h,
            backgroundColor: Colors.transparent,
            borderColor: colors.borderStrong,
            isOutlined: true,
            borderRadius: 999,
            textStyle: TextStyle(
              color: colors.ink,
              fontSize: 13.sp,
              fontWeight: FontWeight.w700,
            ),
          ),
          behavior: ButtonBehavior.tap(onTap: onCustomize),
        ),
      ],
    );
  }
}
