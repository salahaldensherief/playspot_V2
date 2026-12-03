part of 'time_slot_grid.dart';

class _TimeSlotGridState extends State<TimeSlotGrid> {
  int _shiftFilter = 0;
  final Set<String> _waitlistedSlotKeys = {};
  bool _waitlistBusy = false;

  String _slotKey(DateTime date, TimeOfDay slot) =>
      '${date.year}-${date.month}-${date.day}_${slot.hour}:${slot.minute}';

  void _updateWaitlist(VoidCallback change) {
    if (mounted) setState(change);
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = FontsManager.isArabic(context);
    final textScale = MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
    final slotAspectRatio = textScale > 1.25 ? 1.25 : 1.55;
    return BlocBuilder<BookingCubit, BookingState>(
      buildWhen: (previous, current) =>
          previous.status != current.status ||
          previous.bookedTimeSlots != current.bookedTimeSlots ||
          previous.slotPrices != current.slotPrices ||
          previous.startTime != current.startTime ||
          previous.durationMinutes != current.durationMinutes ||
          previous.selectedDate != current.selectedDate,
      builder: (context, state) {
        if (state.status == BookingStatus.loading &&
            state.bookedTimeSlots.isEmpty) {
          return SizedBox(height: 100.h, child: const AppLoader(size: 30));
        }

        final slots = _generateFutureSlots(
          widget.lounge.openingTime,
          widget.lounge.closingTime,
          state,
        );

        if (slots.isEmpty) {
          return _buildFullyBookedOrPastBanner(context);
        }

        final hasMorning = slots.any((s) => s.hour >= 6 && s.hour < 16);
        final hasAfternoon = slots.any((s) => s.hour >= 16 && s.hour < 22);
        final hasNight = slots.any((s) => s.hour >= 22 || s.hour < 6);

        if (_shiftFilter == 1 && !hasMorning) _shiftFilter = 0;
        if (_shiftFilter == 2 && !hasAfternoon) _shiftFilter = 0;
        if (_shiftFilter == 3 && !hasNight) _shiftFilter = 0;

        final availableShiftCount =
            (hasMorning ? 1 : 0) + (hasAfternoon ? 1 : 0) + (hasNight ? 1 : 0);

        List<TimeOfDay> filteredSlots = slots;
        if (_shiftFilter == 1 && hasMorning) {
          filteredSlots = slots
              .where((s) => s.hour >= 6 && s.hour < 16)
              .toList();
        } else if (_shiftFilter == 2 && hasAfternoon) {
          filteredSlots = slots
              .where((s) => s.hour >= 16 && s.hour < 22)
              .toList();
        } else if (_shiftFilter == 3 && hasNight) {
          filteredSlots = slots
              .where((s) => s.hour >= 22 || s.hour < 6)
              .toList();
        }
        if (filteredSlots.isEmpty) filteredSlots = slots;

        final selectedStart = state.startTime;
        final maxFreeHours = selectedStart != null
            ? _calculateMaxContinuousFreeHours(selectedStart, slots, state)
            : 0.0;

        final colors = PlaySpotColors.of(context);
        return Container(
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 14.h),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(20.r),
            border: Border.all(
              color: colors.isDark
                  ? colors.borderStrong
                  : colors.border,
            ),
            boxShadow: colors.isDark ? const [] : colors.cardShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Design Board Header: Available Start Times + Selected Slot Duration
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: AppText(
                      text: AppStrings.availableStartTimes.tr(),
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w800,
                      color: colors.ink,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 9.w,
                      vertical: 4.h,
                    ),
                    decoration: BoxDecoration(
                      color: colors.accentSoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: AppText(
                      text: state.getFormattedDuration(isArabic),
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w700,
                      color: colors.isDark
                          ? colors.secondaryAccent
                          : colors.accent,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 12.h),

              if (availableShiftCount > 1) ...[
                Row(
                  children: [
                    _buildShiftFilterChip(0, AppStrings.all.tr()),
                    if (hasMorning) ...[
                      SizedBox(width: 6.w),
                      _buildShiftFilterChip(
                        1,
                        AppStrings.morning.tr(),
                        icon: Icons.wb_sunny_outlined,
                      ),
                    ],
                    if (hasAfternoon) ...[
                      SizedBox(width: 6.w),
                      _buildShiftFilterChip(
                        2,
                        AppStrings.afternoon.tr(),
                        icon: Icons.wb_twilight_rounded,
                      ),
                    ],
                    if (hasNight) ...[
                      SizedBox(width: 6.w),
                      _buildShiftFilterChip(
                        3,
                        AppStrings.evening.tr(),
                        icon: Icons.nightlight_outlined,
                      ),
                    ],
                  ],
                ),
                SizedBox(height: 12.h),
              ],

              // Clean 3-Column Scannable Available Start Times Grid (Design Board Screen 05)
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: filteredSlots.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 8.w,
                  mainAxisSpacing: 8.h,
                  childAspectRatio: slotAspectRatio,
                ),
                itemBuilder: (context, index) {
                  final slot = filteredSlots[index];
                  final isBooked = _isSlotBooked(slot, state);
                  final slotPrice = state.getSlotPrice(slot);
                  final isPeak = slotPrice?.isPeak ?? false;
                  final rateVal = slotPrice?.hourlyRate;

                  final isSelectedStart =
                      state.startTime?.hour == slot.hour &&
                      state.startTime?.minute == slot.minute;
                  final isInSelectionSpan = _isPartOfCurrentSelection(
                    slot,
                    state,
                  );
                  final slotKey = _slotKey(state.selectedDate, slot);
                  final isWaitlisted = _waitlistedSlotKeys.contains(slotKey);

                  return _buildGridSlotCell(
                    key: ValueKey(slotKey),
                    colors: colors,
                    timeLabel: _formatTime(slot),
                    booked: isBooked,
                    selected: isSelectedStart,
                    inRange: isInSelectionSpan,
                    peak: isPeak,
                    waitlisted: isWaitlisted,
                    hourlyRate: rateVal,
                    onTap: () {
                      if (isBooked) {
                        _requestWaitlist(context, slot);
                      } else {
                        context.read<BookingCubit>().selectStartTime(slot);
                      }
                    },
                  );
                },
              ),

              if (selectedStart != null) ...[
                SizedBox(height: 12.h),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 12.w,
                    vertical: 10.h,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceSunken,
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(
                      color: colors.accent.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.check_circle_rounded,
                        color: colors.success,
                        size: 19.sp,
                      ),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AppText(
                              text:
                                  '${AppStrings.startTime.tr()}: ${_formatTime(selectedStart)}',
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w700,
                              color: colors.ink,
                            ),
                            SizedBox(height: 2.h),
                            AppText(
                              text:
                                  '${AppStrings.available.tr()} ${AppStrings.hourPlural.tr(args: [maxFreeHours.toStringAsFixed(1)])}',
                              fontSize: 10.5.sp,
                              color: colors.success,
                              fontWeight: FontWeight.w600,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildGridSlotCell({
    Key? key,
    required PlaySpotColors colors,
    required String timeLabel,
    required bool booked,
    required bool selected,
    required bool inRange,
    required bool peak,
    required bool waitlisted,
    required double? hourlyRate,
    required VoidCallback onTap,
  }) {
    final bgColor = selected
        ? colors.accent
        : inRange
        ? colors.accentSoft
        : booked
        ? colors.surfaceSunken.withValues(alpha: 0.5)
        : colors.surfaceSunken;

    final borderColor = selected
        ? colors.accent
        : inRange
        ? colors.accent.withValues(alpha: 0.55)
        : waitlisted
        ? colors.warning
        : colors.border;

    final textColor = selected
        ? colors.onAccent
        : booked
        ? colors.inkMuted
        : inRange
        ? (colors.isDark ? colors.secondaryAccent : colors.accent)
        : colors.ink;

    return Opacity(
      key: key,
      opacity: booked && !waitlisted ? 0.45 : 1.0,
      child: Material(
        color: bgColor,
        borderRadius: BorderRadius.circular(12.r),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 6.h),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(
                color: borderColor,
                width: selected ? 1.5 : 1.0,
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AppText(
                    text: timeLabel,
                    fontSize: 12.sp,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                    color: textColor,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (hourlyRate != null && !booked) ...[
                    SizedBox(height: 2.h),
                    AppText(
                      text:
                          '${hourlyRate.toStringAsFixed(0)} ${AppStrings.egp.tr()}',
                      fontSize: 9.5.sp,
                      fontWeight: FontWeight.w600,
                      color: selected
                          ? colors.onAccent.withValues(alpha: 0.85)
                          : peak
                          ? colors.warning
                          : colors.inkMuted,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ] else if (booked) ...[
                    SizedBox(height: 2.h),
                    AppText(
                      text: waitlisted
                          ? AppStrings.waitlistJoined.tr()
                          : AppStrings.booked.tr(),
                      fontSize: 9.sp,
                      fontWeight: FontWeight.w600,
                      color: waitlisted ? colors.warning : colors.inkMuted,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildShiftFilterChip(int index, String label, {IconData? icon}) {
    final colors = PlaySpotColors.of(context);
    final isSelected = _shiftFilter == index;
    final fgColor = isSelected
        ? (colors.isDark ? colors.secondaryAccent : colors.accent)
        : colors.inkSecondary;

    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _shiftFilter = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 7.h),
          decoration: BoxDecoration(
            color: isSelected ? colors.accentSoft : colors.surfaceSunken,
            borderRadius: BorderRadius.circular(10.r),
            border: Border.all(
              color: isSelected ? colors.accent : colors.border,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 12.sp, color: fgColor),
                SizedBox(width: 4.w),
              ],
              Flexible(
                child: AppText(
                  text: label,
                  fontSize: 10.5.sp,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: fgColor,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFullyBookedOrPastBanner(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: colors.warningSoft,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: colors.warning.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline, color: colors.warning, size: 20.sp),
          SizedBox(width: 10.w),
          Expanded(
            child: AppText(
              text: AppStrings.allSlotsBookedOrPast.tr(),
              fontSize: 12.sp,
              color: colors.warning,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
