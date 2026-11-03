import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/app_colors.dart';
import 'package:playspot/art_core/theme/app_sizes.dart';
import 'package:playspot/art_core/utils/extensions/spacing_extensions.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/art_core/widgets/text/price_widget.dart';
import 'package:playspot/features/booking/data/models/booking_params.dart';
import 'package:playspot/features/booking/domain/entities/booking_price_quote.dart';

import '../booking_cubit.dart';
import '../booking_state.dart';

class BookingSessionSummary extends StatelessWidget {
  final BookingDetailsParams params;

  const BookingSessionSummary({super.key, required this.params});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<BookingCubit, BookingState>(
      buildWhen: (previous, current) =>
          previous.roomActivityIds != current.roomActivityIds ||
          previous.startTime != current.startTime ||
          previous.durationMinutes != current.durationMinutes ||
          previous.playMode != current.playMode ||
          previous.priceQuote != current.priceQuote ||
          previous.extraControllersCount != current.extraControllersCount,
      builder: (context, state) {
        final startTime = state.startTime;
        if (startTime == null) return const SizedBox.shrink();

        final isArabic = context.locale.languageCode == 'ar';
        final start = DateTime(2000, 1, 1, startTime.hour, startTime.minute);
        final end = start.add(Duration(minutes: state.durationMinutes));
        final endTime = TimeOfDay.fromDateTime(end);

        final offerInfo = state.getOfferInfo(params, isArabic);
        final subtotals = state.getCalculatedSubtotals(params, isArabic);
        final origRoomSubtotal =
            (subtotals['originalRoomSubtotal'] as num?)?.toDouble() ?? 0.0;
        final discRoomSubtotal =
            (subtotals['discountedRoomSubtotal'] as num?)?.toDouble() ?? 0.0;
        final roomDiscountAmount =
            (subtotals['roomDiscountAmount'] as num?)?.toDouble() ?? 0.0;
        final priceQuote =
            params.rooms.length <= 1 && state.roomActivityIds.isEmpty
            ? state.priceQuote
            : null;

        return Container(
          padding: 16.allPadding,
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.circular(AppSizes.r16),
            border: Border.all(color: AppColors.borderDefault),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText(
                text: AppStrings.sessionDetails.tr(),
                fontSize: 16.sp,
                fontWeight: FontWeight.bold,
                color: AppColors.white,
              ),
              16.verticalSpace,
              _buildSummaryRow(
                AppStrings.selectTime.tr(),
                _formatTimeRange(startTime, endTime, isArabic),
              ),
              8.verticalSpace,
              _buildSummaryRow(
                AppStrings.playMode.tr(),
                state.playMode == PlayMode.single
                    ? AppStrings.singlePlay.tr()
                    : AppStrings.multiPlay.tr(),
              ),
              if (state.extraControllersCount > 0) ...[
                8.verticalSpace,
                _buildSummaryRow(
                  AppStrings.extraControllers.tr(),
                  "+${state.extraControllersCount}",
                ),
              ],
              8.verticalSpace,
              _buildSummaryRow(
                AppStrings.duration.tr(),
                state.getFormattedDuration(isArabic),
              ),

              // Segments Breakdown Section (If server returns segments crossing different rates)
              if (priceQuote != null && priceQuote.segments.isNotEmpty) ...[
                const Divider(color: AppColors.borderDefault, height: 20),
                Row(
                  children: [
                    Icon(
                      Icons.pie_chart_outline_rounded,
                      color: AppColors.neonBlue,
                      size: 14.sp,
                    ),
                    SizedBox(width: 6.w),
                    AppText(
                      text: AppStrings.pricingSegmentsBreakdown.tr(),
                      fontSize: 12.sp,
                      fontWeight: FontWeight.bold,
                      color: Colors.white70,
                    ),
                  ],
                ),
                SizedBox(height: 8.h),
                ...priceQuote.segments.map(
                  (seg) => _buildSegmentRow(seg, isArabic),
                ),
              ],

              const Divider(color: AppColors.borderDefault, height: 24),
              if (offerInfo.hasOffer) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    AppText(
                      text:
                          offerInfo.discountLabel ??
                          AppStrings.activeOffer.tr(),
                      fontSize: 12.sp,
                      color: AppColors.success,
                      fontWeight: FontWeight.bold,
                    ),
                    AppText(
                      text:
                          "-${roomDiscountAmount.toStringAsFixed(0)} ${AppStrings.egp.tr()}",
                      fontSize: 12.sp,
                      color: AppColors.success,
                      fontWeight: FontWeight.bold,
                    ),
                  ],
                ),
                8.verticalSpace,
              ],
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  AppText(
                    text: AppStrings.estimatedRoomSubtotal.tr(),
                    fontSize: 14.sp,
                    fontWeight: FontWeight.bold,
                    color: AppColors.white,
                  ),
                  Row(
                    children: [
                      if (offerInfo.hasOffer) ...[
                        AppText(
                          text:
                              "${origRoomSubtotal.toStringAsFixed(0)} ${AppStrings.egp.tr()}",
                          style: TextStyle(
                            color: AppColors.textSecondary.withValues(
                              alpha: 0.5,
                            ),
                            fontSize: 12.sp,
                            fontWeight: FontWeight.bold,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                        8.horizontalSpace,
                      ],
                      PriceWidget(
                        price: discRoomSubtotal,
                        fontSize: 18.sp,
                        color: offerInfo.hasOffer
                            ? AppColors.success
                            : AppColors.neonBlue,
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              AppText(
                text: AppStrings.bookingEstimateNotice.tr(),
                fontSize: 12,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSegmentRow(PricingSegment seg, bool isArabic) {
    final fromTime = seg.from.length >= 5 ? seg.from.substring(0, 5) : seg.from;
    final toTime = seg.to.length >= 5 ? seg.to.substring(0, 5) : seg.to;
    final isPeak = seg.isPeak;

    return Padding(
      padding: EdgeInsets.symmetric(vertical: 3.h),
      child: Row(
        children: [
          Icon(
            isPeak
                ? Icons.local_fire_department_rounded
                : Icons.schedule_rounded,
            color: isPeak ? AppColors.warning : AppColors.neonBlue,
            size: 13.sp,
          ),
          SizedBox(width: 6.w),
          AppText(
            text:
                "$fromTime - $toTime ${isPeak ? "(${AppStrings.peak.tr()})" : ''}",
            fontSize: 11.sp,
            color: Colors.white70,
          ),
          const Spacer(),
          AppText(
            text: "${seg.amount.toStringAsFixed(0)} ${AppStrings.egp.tr()}",
            fontSize: 11.sp,
            fontWeight: FontWeight.bold,
            color: isPeak ? AppColors.warning : Colors.white,
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        AppText(text: label, fontSize: 13.sp, color: AppColors.textSecondary),
        AppText(
          text: value,
          fontSize: 13.sp,
          fontWeight: FontWeight.bold,
          color: AppColors.white,
        ),
      ],
    );
  }

  String _formatTimeRange(TimeOfDay start, TimeOfDay end, bool isArabic) {
    final startHour = start.hourOfPeriod == 0 ? 12 : start.hourOfPeriod;
    final startMin = start.minute.toString().padLeft(2, '0');
    final startPeriod = start.period == DayPeriod.am
        ? (isArabic ? 'ص' : 'AM')
        : (isArabic ? 'م' : 'PM');

    final endHour = end.hourOfPeriod == 0 ? 12 : end.hourOfPeriod;
    final endMin = end.minute.toString().padLeft(2, '0');
    final endPeriod = end.period == DayPeriod.am
        ? (isArabic ? 'ص' : 'AM')
        : (isArabic ? 'م' : 'PM');

    if (start.period == end.period) {
      return '$startHour:$startMin – $endHour:$endMin $endPeriod';
    }
    return '$startHour:$startMin $startPeriod – $endHour:$endMin $endPeriod';
  }
}
