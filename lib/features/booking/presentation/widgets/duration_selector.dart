import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/widgets/cards/play_spot_surface_card.dart';
import '../../../../art_core/widgets/chips/play_spot_filter_pill.dart';
import '../../../../art_core/widgets/text/app_text.dart';
import '../booking_cubit.dart';
import '../booking_state.dart';

class DurationSelector extends StatelessWidget {
  const DurationSelector({super.key});

  static const List<int> _presetMinutes = [60, 120, 180, 240];

  @override
  Widget build(BuildContext context) {
    final bookingCubit = context.read<BookingCubit>();
    final isArabic = context.locale.languageCode == 'ar';
    final colors = PlaySpotColors.of(context);

    return BlocBuilder<BookingCubit, BookingState>(
      buildWhen: (previous, current) =>
          previous.durationMinutes != current.durationMinutes ||
          previous.startTime != current.startTime ||
          previous.bookedTimeSlots != current.bookedTimeSlots,
      builder: (context, state) {
        final maxDuration = bookingCubit.getMaxAvailableDurationMinutes();
        final canIncrease = state.durationMinutes < maxDuration;
        final canDecrease = state.durationMinutes > 15;
        final unitLabel = AppStrings.hourUnit.tr();

        return PlaySpotSurfaceCard(
          padding: EdgeInsets.all(14.w),
          borderRadius: 18.r,
          borderColor: !canIncrease && state.startTime != null
              ? colors.warning.withValues(alpha: 0.5)
              : colors.border,
          child: Column(
            children: [
              Row(
                children: [
                  for (var i = 0; i < _presetMinutes.length; i++) ...[
                    if (i > 0) SizedBox(width: 8.w),
                    Expanded(
                      child: Opacity(
                        opacity: _presetMinutes[i] <= maxDuration ? 1.0 : 0.4,
                        child: PlaySpotFilterPill(
                          label: '${_presetMinutes[i] ~/ 60} $unitLabel',
                          selected: state.durationMinutes == _presetMinutes[i],
                          onTap: _presetMinutes[i] <= maxDuration
                              ? () => bookingCubit.updateDuration(
                                  _presetMinutes[i] - state.durationMinutes,
                                )
                              : () {},
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              SizedBox(height: 12.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    icon: Icon(
                      Icons.remove_circle_outline_rounded,
                      color: canDecrease
                          ? colors.inkSecondary
                          : colors.inkMuted.withValues(alpha: 0.3),
                      size: 26.sp,
                    ),
                    onPressed: canDecrease
                        ? () => bookingCubit.updateDuration(-30)
                        : null,
                  ),
                  SizedBox(width: 16.w),
                  AppText(
                    text: state.getFormattedDuration(isArabic),
                    fontSize: 18.sp,
                    fontWeight: FontWeight.w800,
                    color: colors.ink,
                  ),
                  SizedBox(width: 16.w),
                  IconButton(
                    icon: Icon(
                      Icons.add_circle_outline_rounded,
                      color: canIncrease
                          ? colors.accent
                          : colors.inkMuted.withValues(alpha: 0.3),
                      size: 26.sp,
                    ),
                    onPressed: canIncrease
                        ? () => bookingCubit.updateDuration(30)
                        : null,
                  ),
                ],
              ),
              if (!canIncrease && state.startTime != null) ...[
                SizedBox(height: 6.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      color: colors.warning,
                      size: 13.sp,
                    ),
                    SizedBox(width: 4.w),
                    Flexible(
                      child: AppText(
                        text: AppStrings.maxDurationBeforeNextBooking.tr(),
                        fontSize: 11.sp,
                        color: colors.warning,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
