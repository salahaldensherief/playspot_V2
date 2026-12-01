import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/widgets/cards/play_spot_surface_card.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';

class BookingRejectedDialog extends StatelessWidget {
  final String rejectionReason;
  final VoidCallback onRetry;
  final VoidCallback onCancel;

  const BookingRejectedDialog({
    super.key,
    required this.rejectionReason,
    required this.onRetry,
    required this.onCancel,
  });

  static Future<void> show({
    required BuildContext context,
    required String rejectionReason,
    required VoidCallback onRetry,
    required VoidCallback onCancel,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => BookingRejectedDialog(
        rejectionReason: rejectionReason,
        onRetry: onRetry,
        onCancel: onCancel,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: 24.w),
      child: PlaySpotSurfaceCard(
        borderRadius: 24,
        padding: EdgeInsets.all(24.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: EdgeInsets.all(16.w),
              decoration: BoxDecoration(
                color: colors.dangerSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.cancel_rounded,
                color: colors.danger,
                size: 48.sp,
              ),
            ),
            SizedBox(height: 16.h),
            AppText(
              text: AppStrings.bookingDeclinedTitle.tr(),
              fontSize: 20.sp,
              fontWeight: FontWeight.bold,
              color: colors.ink,
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 12.h),

            Container(
              width: double.infinity,
              padding: EdgeInsets.all(16.w),
              decoration: BoxDecoration(
                color: colors.dangerSoft,
                borderRadius: BorderRadius.circular(16.r),
                border: Border.all(
                  color: colors.danger.withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(
                    text: AppStrings.bookingDeclinedReasonLabel.tr(),
                    fontSize: 12.sp,
                    fontWeight: FontWeight.bold,
                    color: colors.danger,
                  ),
                  SizedBox(height: 6.h),
                  AppText(
                    text: rejectionReason.isNotEmpty
                        ? rejectionReason
                        : AppStrings.bookingDeclinedNoReason.tr(),
                    fontSize: 13.sp,
                    color: colors.ink,
                    height: 1.4,
                  ),
                ],
              ),
            ),
            SizedBox(height: 24.h),

            Row(
              children: [
                Expanded(
                  child: AppButton(
                    content: ButtonContent(label: AppStrings.cancel.tr()),
                    buttonConfig: ButtonConfig(
                      height: 48.h,
                      backgroundColor: Colors.transparent,
                      borderColor: colors.borderStrong,
                      isOutlined: true,
                      borderRadius: 12.r,
                      textStyle: TextStyle(
                        color: colors.inkSecondary,
                        fontWeight: FontWeight.w600,
                        fontSize: 13.sp,
                      ),
                    ),
                    behavior: ButtonBehavior.tap(
                      onTap: () {
                        Navigator.pop(context);
                        onCancel();
                      },
                    ),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: AppButton(
                    content: ButtonContent(label: AppStrings.retryPayment.tr()),
                    buttonConfig: ButtonConfig(
                      height: 48.h,
                      gradient: colors.primaryGradient,
                      borderRadius: 12.r,
                    ),
                    behavior: ButtonBehavior.tap(
                      onTap: () {
                        Navigator.pop(context);
                        onRetry();
                      },
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
