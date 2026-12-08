part of 'time_slot_grid.dart';

extension _TimeSlotAvailability on _TimeSlotGridState {
  List<TimeOfDay> _generateFutureSlots(
    String openStr,
    String closeStr,
    BookingState state,
  ) {
    final candidates = const OperationalSlotClock().generateAvailableSlots(
      selectedDate: state.selectedDate,
      opensAt: openStr,
      closesAt: closeStr,
    );

    if (state.slotPrices.isEmpty) return candidates;

    final List<TimeOfDay> list = [];
    for (final slot in candidates) {
      // Rule #2: if slotPrices is available and slot price rate <= 0 (unpriced slot), hide it!
      final slotPrice = state.getSlotPrice(slot);
      if (slotPrice != null && !slotPrice.isValidPriced) {
        continue; // Hide slot!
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

  String _formatTime(TimeOfDay time) =>
      MaterialLocalizations.of(context).formatTimeOfDay(time);
}
