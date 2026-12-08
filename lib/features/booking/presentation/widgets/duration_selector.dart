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

  static const List<int> _presetMinutes = [60, 120, 180];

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
        final isOpenSelected =
            maxDuration > 180 && state.durationMinutes == maxDuration;

        return PlaySpotSurfaceCard(
          padding: EdgeInsets.all(14.w),
          borderRadius: 18.r,
          borderColor:
              !canIncrease && state.startTime != null && !isOpenSelected
              ? colors.warning.withValues(alpha: 0.5)
              : colors.border,
          child: Column(
            children: [
              // 4 Quick Duration Pills matching Design Board: 1 hr · 2 hrs · 3 hrs · Open
              Row(
                children: [
                  for (var i = 0; i < _presetMinutes.length; i++) ...[
                    if (i > 0) SizedBox(width: 6.w),
                    Expanded(
                      child: Opacity(
                        opacity: _presetMinutes[i] <= maxDuration ? 1.0 : 0.4,
                        child: PlaySpotFilterPill(
                          label: '${_presetMinutes[i] ~/ 60} $unitLabel',
                          selected:
                              !isOpenSelected &&
                              state.durationMinutes == _presetMinutes[i],
                          onTap: _presetMinutes[i] <= maxDuration
                              ? () => bookingCubit.setDurationMinutes(
                                  _presetMinutes[i],
                                )
                              : () {},
                        ),
                      ),
                    ),
                  ],
                  SizedBox(width: 6.w),
                  Expanded(
                    child: Opacity(
                      opacity: maxDuration >= 60 ? 1.0 : 0.4,
                      child: PlaySpotFilterPill(
                        label: AppStrings.openTimeDuration.tr(),
                        selected: isOpenSelected,
                        onTap: maxDuration >= 60
                            ? () => bookingCubit.setDurationMinutes(maxDuration)
                            : () {},
                      ),
                    ),
                  ),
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
                  SizedBox(width: 14.w),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppText(
                        text: isOpenSelected
                            ? '${AppStrings.openTimeDuration.tr()} (${state.getFormattedDuration(isArabic)})'
                            : state.getFormattedDuration(isArabic),
                        fontSize: isOpenSelected ? 15.sp : 18.sp,
                        fontWeight: FontWeight.w800,
                        color: isOpenSelected
                            ? (colors.isDark
                                  ? colors.secondaryAccent
                                  : colors.accent)
                            : colors.ink,
                      ),
                    ],
                  ),
                  SizedBox(width: 14.w),
                  IconButton(
                    icon: Icon(
                      Icons.add_circle_outline_rounded,
                      color: canIncrease
                          ? (colors.isDark
                                ? colors.secondaryAccent
                                : colors.accent)
                          : colors.inkMuted.withValues(alpha: 0.3),
                      size: 26.sp,
                    ),
                    onPressed: canIncrease
                        ? () => bookingCubit.updateDuration(30)
                        : null,
                  ),
                ],
              ),
              if (!canIncrease &&
                  state.startTime != null &&
                  !isOpenSelected) ...[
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
