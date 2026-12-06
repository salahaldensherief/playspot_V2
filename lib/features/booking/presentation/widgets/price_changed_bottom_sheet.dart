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

import '../../domain/entities/booking_price_quote.dart';

class PriceChangedBottomSheet extends StatelessWidget {
  final double oldPrice;
  final double newPrice;
  final BookingPriceQuote? newQuote;

  const PriceChangedBottomSheet({
    super.key,
    required this.oldPrice,
    required this.newPrice,
    this.newQuote,
  });

  static Future<bool> show(
    BuildContext context, {
    required double oldPrice,
    required double newPrice,
    BookingPriceQuote? newQuote,
  }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PriceChangedBottomSheet(
        oldPrice: oldPrice,
        newPrice: newPrice,
        newQuote: newQuote,
      ),
    );
    return result == true;
  }

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final quote = newQuote;

    return Container(
      constraints: BoxConstraints(maxHeight: 0.85.sh),
      padding: EdgeInsetsDirectional.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: Padding(
        padding: EdgeInsets.all(20.w),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40.w,
                  height: 4.h,
                  decoration: BoxDecoration(
                    color: colors.borderStrong,
                    borderRadius: BorderRadius.circular(2.r),
                  ),
                ),
              ),
              SizedBox(height: 16.h),

              Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(8.w),
                    decoration: BoxDecoration(
                      color: colors.warningSoft,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.price_change_rounded,
                      color: colors.warning,
                      size: 24.sp,
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: AppText(
                      text: AppStrings.priceUpdated.tr(),
                      fontSize: 18.sp,
                      fontWeight: FontWeight.bold,
                      color: colors.ink,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 12.h),

              AppText(
                text: AppStrings.priceUpdatedDesc.tr(),
                fontSize: 13.sp,
                color: colors.inkSecondary,
                height: 1.4,
              ),
              SizedBox(height: 16.h),

              if (newPrice > 0 || newQuote != null)
                PlaySpotSurfaceCard(
                  padding: EdgeInsets.all(14.w),
                  borderRadius: 12,
                  backgroundColor: colors.surfaceSunken,
                  elevated: false,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      if (oldPrice > 0) ...[
                        Expanded(
                          child: Column(
                            children: [
                              AppText(
                                text: AppStrings.oldPrice.tr(),
                                fontSize: 11.sp,
                                color: colors.inkMuted,
                              ),
                              SizedBox(height: 4.h),
                              AppText(
                                text:
                                    '${oldPrice.toStringAsFixed(0)} ${AppStrings.egp.tr()}',
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  color: colors.inkMuted,
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.arrow_forward_rounded,
                          color: colors.accent,
                          size: 18.sp,
                        ),
                      ],
                      Expanded(
                        child: Column(
                          children: [
                            AppText(
                              text: AppStrings.newTotalPrice.tr(),
                              fontSize: 11.sp,
                              color: colors.inkMuted,
                            ),
                            SizedBox(height: 4.h),
                            AppText(
                              text:
                                  '${newPrice.toStringAsFixed(0)} ${AppStrings.egp.tr()}',
                              fontSize: 18.sp,
                              fontWeight: FontWeight.bold,
                              color: colors.success,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

              if (quote != null && quote.segments.isNotEmpty) ...[
                SizedBox(height: 12.h),
                AppText(
                  text: AppStrings.segmentBreakdown.tr(),
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w600,
                  color: colors.inkSecondary,
                ),
                SizedBox(height: 6.h),
                ...quote.segments.map((seg) {
                  final fromTime = seg.from.length >= 5
                      ? seg.from.substring(0, 5)
                      : seg.from;
                  final toTime = seg.to.length >= 5
                      ? seg.to.substring(0, 5)
                      : seg.to;
                  return Padding(
                    padding: EdgeInsets.symmetric(vertical: 2.h),
                    child: Row(
                      children: [
                        Icon(
                          seg.isPeak
                              ? Icons.local_fire_department_rounded
                              : Icons.schedule_rounded,
                          color: seg.isPeak ? colors.warning : colors.accent,
                          size: 14.sp,
                        ),
                        SizedBox(width: 6.w),
                        AppText(
                          text: '$fromTime - $toTime',
                          fontSize: 11.sp,
                          color: colors.inkSecondary,
                        ),
                        const Spacer(),
                        AppText(
                          text:
                              '${seg.amount.toStringAsFixed(0)} ${AppStrings.egp.tr()}',
                          fontSize: 11.sp,
                          fontWeight: FontWeight.bold,
                          color: colors.ink,
                        ),
                      ],
                    ),
                  );
                }),
              ],

              SizedBox(height: 20.h),

              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      content: ButtonContent(label: AppStrings.cancel.tr()),
                      buttonConfig: ButtonConfig(
                        height: 44.h,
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
                        onTap: () => Navigator.pop(context, false),
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    flex: 2,
                    child: AppButton(
                      content: ButtonContent(
                        label: AppStrings.proceedWithNewPrice.tr(),
                      ),
                      buttonConfig: ButtonConfig(
                        height: 44.h,
                        gradient: colors.primaryGradient,
                        borderRadius: 12.r,
                      ),
                      behavior: ButtonBehavior.tap(
                        onTap: () => Navigator.pop(context, true),
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 8.h),
            ],
          ),
        ),
      ),
    );
  }
}
