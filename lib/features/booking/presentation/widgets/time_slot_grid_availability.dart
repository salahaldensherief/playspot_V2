part of 'time_slot_grid.dart';

extension _TimeSlotAvailability on _TimeSlotGridState {
  List<TimeOfDay> _generateFutureSlots(
    String openStr,
    String closeStr,
    BookingState state,
  ) {
    final opening = _parseMinutes(openStr, 10 * 60);
    final start = ((opening + 14) ~/ 15) * 15;
    int end = _parseMinutes(closeStr, 2 * 60);

    if (end <= opening) {
      end += 24 * 60;
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final selectedDate = DateTime(
      state.selectedDate.year,
      state.selectedDate.month,
      state.selectedDate.day,
    );
    final isToday = selectedDate.isAtSameMomentAs(today);
    final isPastDate = selectedDate.isBefore(today);

    if (isPastDate) return [];

    final List<TimeOfDay> list = [];
    for (int minute = start; minute + 15 <= end; minute += 15) {
      final slot = TimeOfDay(hour: (minute ~/ 60) % 24, minute: minute % 60);

      if (isToday) {
        final slotDateTime = const OperationalSlotClock().resolve(
          businessDate: selectedDate,
          slot: slot,
          opensAt: openStr,
          closesAt: closeStr,
        );
        if (slotDateTime.isBefore(now.add(const Duration(minutes: 5)))) {
          continue;
        }
      }

      // Rule #2: if slotPrices is available and slot price rate <= 0 (unpriced slot), hide it!
      if (state.slotPrices.isNotEmpty) {
        final slotPrice = state.getSlotPrice(slot);
        if (slotPrice != null && !slotPrice.isValidPriced) {
          continue; // Hide slot!
        }
      }

      list.add(slot);
    }
    return list;
  }

  bool _isSlotBooked(TimeOfDay slot, BookingState state) {
    return state.bookedTimeSlots.any(
      (b) => b.hour == slot.hour && b.minute == slot.minute,
    );
  }

  double _calculateMaxContinuousFreeHours(
    TimeOfDay start,
    List<TimeOfDay> allSlots,
    BookingState state,
  ) {
    final startIndex = allSlots.indexWhere(
      (s) => s.hour == start.hour && s.minute == start.minute,
    );
    if (startIndex == -1) return 0.0;

    int count = 0;
    for (int i = startIndex; i < allSlots.length; i++) {
      if (_isSlotBooked(allSlots[i], state)) break;
      count++;
    }
    return (count * 15) / 60.0;
  }

  bool _isPartOfCurrentSelection(TimeOfDay slot, BookingState state) {
    final startTime = state.startTime;
    if (startTime == null) return false;

    DateTime resolve(TimeOfDay value) => const OperationalSlotClock().resolve(
      businessDate: state.selectedDate,
      slot: value,
      opensAt: widget.lounge.openingTime,
      closesAt: widget.lounge.closingTime,
    );
    final start = resolve(startTime);
    final candidate = resolve(slot);
    return !candidate.isBefore(start) &&
        candidate.isBefore(start.add(Duration(minutes: state.durationMinutes)));
  }

  int _parseMinutes(String str, int fallback) {
    final parts = str.trim().split(':');
    final hour = parts.isEmpty ? null : int.tryParse(parts[0]);
    final minute = parts.length < 2 ? null : int.tryParse(parts[1]);
    if (hour == null ||
        minute == null ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59) {
      return fallback;
    }
    return hour * 60 + minute;
  }

  String _formatTime(TimeOfDay time) =>
      MaterialLocalizations.of(context).formatTimeOfDay(time);
}
