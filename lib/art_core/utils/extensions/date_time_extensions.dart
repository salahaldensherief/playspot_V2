import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

extension DateTimeExtensions on DateTime {
  /// Formats date to: "Today, MMMM d" or "EEEE, MMMM d"
  String toAppDateString({String? locale}) {
    if (DateFormat('yyyy-MM-dd').format(this) ==
        DateFormat('yyyy-MM-dd').format(DateTime.now())) {
      return "${locale == 'ar' ? 'اليوم' : 'Today'}, ${DateFormat('MMMM d', locale).format(this)}";
    }
    return DateFormat('EEEE, MMMM d', locale).format(this);
  }

  /// Formats DateTime to "h:mm AM/PM"
  String toAppTimeString({String? locale}) {
    return DateFormat('h:mm a', locale).format(this);
  }
}

extension StringTimeExtensions on String {
  /// Formats a time string (HH:mm) to "h:mm AM/PM"
  String toAppTimeString({String? locale}) {
    if (!contains(':')) return this;
    try {
      final parts = split(':');
      final hour = int.parse(parts[0]);
      final minute = int.parse(parts[1]);
      final tod = TimeOfDay(hour: hour, minute: minute);
      if (locale != null) {
        return DateFormat(
          'h:mm a',
          locale,
        ).format(DateTime(2000, 1, 1, hour, minute));
      }

      final h = tod.hourOfPeriod == 0 ? 12 : tod.hourOfPeriod;
      final period = tod.period == DayPeriod.am ? 'AM' : 'PM';
      return "$h:${tod.minute.toString().padLeft(2, '0')} $period";
    } on Object {
      return this;
    }
  }

  /// Formats a time string (HH:mm) to "h AM/PM" (omitting minutes)
  String to12HourFormat() {
    if (!contains(':')) return this;
    try {
      final parts = split(':');
      final hour = int.parse(parts[0]);
      final minute = int.parse(parts[1]);
      final timeOfDay = TimeOfDay(hour: hour, minute: minute);

      final period = timeOfDay.period == DayPeriod.am ? 'AM' : 'PM';
      final hourOfPeriod = timeOfDay.hourOfPeriod == 0
          ? 12
          : timeOfDay.hourOfPeriod;

      return "$hourOfPeriod $period";
    } on Object {
      return this;
    }
  }

  bool get isNotNullOrEmpty => isNotEmpty;
}

extension TimeOfDayExtensions on TimeOfDay {
  /// Formats TimeOfDay to "h:mm AM/PM", localized when [locale] is provided.
  String toAppTimeString({String? locale}) {
    if (locale != null) {
      return DateFormat(
        'h:mm a',
        locale,
      ).format(DateTime(2000, 1, 1, hour, minute));
    }
    final h = hourOfPeriod == 0 ? 12 : hourOfPeriod;
    final period = this.period == DayPeriod.am ? 'AM' : 'PM';
    return "$h:${minute.toString().padLeft(2, '0')} $period";
  }
}
