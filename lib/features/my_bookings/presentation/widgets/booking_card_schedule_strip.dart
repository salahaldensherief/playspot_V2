import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/utils/extensions/date_time_extensions.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import '../../data/models/booking_model.dart';

class BookingCardScheduleStrip extends StatelessWidget {
  final BookingModel booking;
  final bool isUpcoming;

  const BookingCardScheduleStrip({
    super.key,
    required this.booking,
    required this.isUpcoming,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final now = DateTime.now();
    final diff = booking.startDateTime.difference(now);
    final hours = diff.inHours;
    final mins = diff.inMinutes % 60;
    final countdownText = diff.isNegative
        ? AppStrings.today.tr()
        : [
            if (hours > 0) '$hours${AppStrings.hoursShort.tr()}',
            '$mins${AppStrings.minutesShort.tr()}',
          ].join(' ');

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 11.h),
      decoration: BoxDecoration(
        color: colors.surfaceSubtle,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 34.w,
            height: 34.w,
            decoration: BoxDecoration(
              color: colors.accentSoft,
              borderRadius: BorderRadius.circular(10.r),
            ),
            child: Icon(
              Icons.calendar_today_rounded,
              color: colors.accent,
              size: 16.sp,
            ),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  text: DateFormat(
                    'EEE, d MMM',
                    context.locale.languageCode,
                  ).format(booking.date),
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w700,
                  color: colors.ink,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                SizedBox(height: 2.h),
                Row(
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 13.sp,
                      color: colors.inkSecondary,
                    ),
                    SizedBox(width: 4.w),
                    AppText(
                      text: booking.startDateTime.toAppTimeString(
                        locale: context.locale.languageCode,
                      ),
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w600,
                      color: colors.inkSecondary,
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (isUpcoming) ...[
            SizedBox(width: 8.w),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
              decoration: BoxDecoration(
                color: colors.accentSoft,
                borderRadius: BorderRadius.circular(999),
              ),
              child: AppText(
                text: countdownText,
                fontSize: 11.5.sp,
                fontWeight: FontWeight.w800,
                color: colors.accent,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
