import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../../art_core/app_strings.dart';
import '../../../../../art_core/theme/play_spot_theme.dart';
import '../../../../../art_core/widgets/buttons/app_button.dart';
import '../../../../../art_core/widgets/buttons/res/button_behavior.dart';
import '../../../../../art_core/widgets/buttons/res/button_content.dart';
import '../../../../../art_core/widgets/buttons/res/button_style_config.dart';
import '../../../../../art_core/widgets/text/app_text.dart';

class CanteenDockBar extends StatelessWidget {
  final int totalCount;
  final double total;
  final bool isLoading;
  final VoidCallback onOrder;

  const CanteenDockBar({
    super.key,
    required this.totalCount,
    required this.total,
    required this.isLoading,
    required this.onOrder,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Container(
      padding: EdgeInsetsDirectional.only(
        start: 18.w,
        end: 18.w,
        top: 14.h,
        bottom: 18.h,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22.r)),
        border: Border(
          top: BorderSide(color: colors.border, width: 1),
        ),
        boxShadow: colors.cardShadow,
      ),
      child: Row(
        children: [
          Expanded(
            flex: 1,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  text: totalCount > 0
                      ? "$totalCount ${AppStrings.cart.tr()}"
                      : AppStrings.cartEmpty.tr(),
                  fontSize: 11.5.sp,
                  color: colors.inkSecondary,
                  maxLines: 1,
                ),
                SizedBox(height: 2.h),
                AppText(
                  text:
                      "${total.toStringAsFixed(2)} ${AppStrings.egpSymbol.tr()}",
                  fontSize: 17.sp,
                  fontWeight: FontWeight.bold,
                  color: colors.accent,
                ),
              ],
            ),
          ),
          SizedBox(width: 14.w),
          Expanded(
            flex: 2,
            child: AppButton(
              content: ButtonContent(
                label: AppStrings.confirmOrder.tr(),
                icon: Icon(
                  Icons.check_circle_outline_rounded,
                  size: 18.sp,
                  color: totalCount > 0 ? colors.onAccent : colors.inkMuted,
                ),
              ),
              behavior: TapBehavior(
                isEnabled: totalCount > 0 && !isLoading,
                isLoading: isLoading,
                onTap: onOrder,
              ),
              buttonConfig: ButtonConfig(
                height: 48.h,
                gradient: totalCount > 0 ? colors.primaryGradient : null,
                backgroundColor: colors.surfaceSubtle,
                glowColor: totalCount > 0 ? colors.accent : Colors.transparent,
                borderRadius: 999,
                textStyle: TextStyle(
                  color: totalCount > 0 ? colors.onAccent : colors.inkMuted,
                  fontSize: 14.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
