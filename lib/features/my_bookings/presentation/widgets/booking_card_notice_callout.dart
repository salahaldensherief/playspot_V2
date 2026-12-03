import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/core/constants/booking_status.dart';
import '../../data/models/booking_model.dart';

class BookingCardNoticeCallout extends StatelessWidget {
  final BookingModel booking;

  const BookingCardNoticeCallout({super.key, required this.booking});

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final isPending = booking.status == BookingStatus.pending;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: isPending ? colors.warningSoft : colors.surfaceSunken,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(
          color: isPending
              ? colors.warning.withValues(alpha: 0.25)
              : colors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isPending) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.only(top: 1.h),
                  child: Icon(
                    Icons.hourglass_top_rounded,
                    color: colors.warning,
                    size: 15.sp,
                  ),
                ),
                SizedBox(width: 7.w),
                Expanded(
                  child: AppText(
                    text: AppStrings.bookingStatusPendingDesc.tr(),
                    fontSize: 11.5.sp,
                    fontWeight: FontWeight.w600,
                    color: colors.ink,
                    height: 1.35,
                    maxLines: 3,
                  ),
                ),
              ],
            ),
            Divider(
              color: colors.warning.withValues(alpha: 0.2),
              height: 14.h,
            ),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.only(top: 1.h),
                child: Icon(
                  Icons.info_outline_rounded,
                  color: isPending ? colors.warning : colors.inkMuted,
                  size: 14.sp,
                ),
              ),
              SizedBox(width: 7.w),
              Expanded(
                child: AppText(
                  text:
                      '${AppStrings.lateArrivalPolicyTitle.tr()}: ${AppStrings.lateArrivalPolicyDesc.tr()}',
                  fontSize: 11.sp,
                  color: colors.inkSecondary,
                  height: 1.35,
                  maxLines: 3,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
