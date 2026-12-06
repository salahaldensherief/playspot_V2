import 'package:flutter/material.dart';
import 'package:playspot/core/utils/venue_time_converter.dart';

class OperationalSlotClock {
  const OperationalSlotClock();

  /// Resolves the venue's current wall clock in [timeZone] (defaults to
  /// `Africa/Cairo`), independent of the device OS timezone.
  DateTime nowInVenue({DateTime? instant, String? timeZone}) {
    return VenueTimeConverter.toVenueWallClock(
      instant ?? DateTime.now(),
      timeZone: timeZone,
    );
  }

  /// Resolves a slot's venue wall-clock date/time.
  DateTime resolve({
    required DateTime businessDate,
    required TimeOfDay slot,
    required String opensAt,
    required String closesAt,
  }) {
    final opening = _minutes(opensAt);
    final closing = _minutes(closesAt);
    final selected = slot.hour * 60 + slot.minute;
    final nextDay =
        opening != null &&
        closing != null &&
        closing <= opening &&
        selected < closing;
    return DateTime(
      businessDate.year,
      businessDate.month,
      businessDate.day + (nextDay ? 1 : 0),
      slot.hour,
      slot.minute,
    );
  }

  /// Generates 15-minute slots for [selectedDate] filtered against the venue's
  /// operational clock in [timeZone] (defaults to `Africa/Cairo`).
  List<TimeOfDay> generateAvailableSlots({
    required DateTime selectedDate,
    required String opensAt,
    required String closesAt,
    String? timeZone,
    DateTime? nowInstant,
  }) {
    final opening = _minutes(opensAt) ?? 10 * 60;
    final start = ((opening + 14) ~/ 15) * 15;
    var end = _minutes(closesAt) ?? 2 * 60;
    if (end <= opening) {
      end += 24 * 60;
    }

    final venueNowUtc = nowInVenue(instant: nowInstant, timeZone: timeZone);
    final venueNow = DateTime(
      venueNowUtc.year,
      venueNowUtc.month,
      venueNowUtc.day,
      venueNowUtc.hour,
      venueNowUtc.minute,
      venueNowUtc.second,
    );
    final venueToday = DateTime(venueNow.year, venueNow.month, venueNow.day);
    final businessDate = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
    );

    if (businessDate.isBefore(venueToday)) return const [];
    final isToday = businessDate.isAtSameMomentAs(venueToday);
    final minAllowedSlot = venueNow.add(const Duration(minutes: 5));

    final slots = <TimeOfDay>[];
    for (int minute = start; minute + 15 <= end; minute += 15) {
      final slot = TimeOfDay(hour: (minute ~/ 60) % 24, minute: minute % 60);
      if (isToday) {
        final slotDateTime = resolve(
          businessDate: businessDate,
          slot: slot,
          opensAt: opensAt,
          closesAt: closesAt,
        );
        if (slotDateTime.isBefore(minAllowedSlot)) {
          continue;
        }
      }
      slots.add(slot);
    }
    return slots;
  }

  int? _minutes(String raw) {
    final parts = raw.trim().split(':');
    if (parts.length < 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null ||
        minute == null ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59) {
      return null;
    }
    return hour * 60 + minute;
  }
}
