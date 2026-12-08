/// Canonical time conversion boundary between venue wall clock (`date`/`time`
/// SQL columns) and UTC instants (`timestamptz` SQL columns & RPC parameters).
///
/// Rules:
/// - `timestamptz` columns and RPC parameters MUST use [toUtcTimestamptz] /
///   [nowUtcTimestamptz] / [venueWallClockToUtcTimestamptz].
/// - `date` columns and date-only RPC parameters MUST use [toVenueDateString].
/// - `time` columns MUST use [toVenueTimeString].
/// - Never pass a raw local `DateTime.toIso8601String()` across a repository
///   or datasource boundary.
class VenueTimeConverter {
  VenueTimeConverter._();

  static const String defaultTimeZone = 'Africa/Cairo';

  /// Converts an instant to a UTC ISO-8601 string (`...Z`) for `timestamptz`.
  static String toUtcTimestamptz(DateTime instant) =>
      instant.toUtc().toIso8601String();

  /// Nullable variant of [toUtcTimestamptz].
  static String? toNullableUtcTimestamptz(DateTime? instant) =>
      instant == null ? null : toUtcTimestamptz(instant);

  /// Current instant formatted as a UTC ISO-8601 string for `timestamptz`.
  static String nowUtcTimestamptz() => DateTime.now().toUtc().toIso8601String();

  /// Formats a calendar date as `YYYY-MM-DD` without shifting across timezones.
  static String toVenueDateString(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Nullable variant of [toVenueDateString].
  static String? toNullableVenueDateString(DateTime? date) =>
      date == null ? null : toVenueDateString(date);

  /// Formats a wall-clock time as `HH:mm:ss` for SQL `time` columns.
  static String toVenueTimeString(int hour, int minute, [int second = 0]) {
    final h = hour.toString().padLeft(2, '0');
    final m = minute.toString().padLeft(2, '0');
    final s = second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  /// Formats a venue wall-clock date/time as `YYYY-MM-DDTHH:mm:ss` (no zone
  /// suffix) for SQL `timestamp without time zone` parameters interpreted in
  /// `lounges.timezone`.
  static String toVenueWallClockIso(DateTime wallClock) =>
      '${toVenueDateString(wallClock)}T${toVenueTimeString(wallClock.hour, wallClock.minute, wallClock.second)}';

  /// Last occurrence of [weekday] (`DateTime.monday`..`DateTime.sunday`) in
  /// [year]/[month].
  static int _lastWeekdayOfMonth(int year, int month, int weekday) {
    final lastDay = DateTime.utc(year, month + 1, 0);
    final diff = (lastDay.weekday - weekday + 7) % 7;
    return lastDay.day - diff;
  }

  /// Egypt DST rule (Law 24/2023):
  /// - Starts at 00:00 EET (UTC+2) on the last Friday of April (= 22:00 UTC
  ///   the preceding Thursday).
  /// - Ends at 24:00 EEST (UTC+3) on the last Thursday of October (= 21:00 UTC
  ///   on the last Thursday of October).
  static bool isEgyptDstUtc(DateTime utcInstant) {
    final utc = utcInstant.toUtc();
    if (utc.year < 2023) return false;
    final lastFridayApril = _lastWeekdayOfMonth(
      utc.year,
      DateTime.april,
      DateTime.friday,
    );
    final dstStartUtc = DateTime.utc(
      utc.year,
      DateTime.april,
      lastFridayApril,
    ).subtract(const Duration(hours: 2));

    final lastThursdayOctober = _lastWeekdayOfMonth(
      utc.year,
      DateTime.october,
      DateTime.thursday,
    );
    final dstEndUtc = DateTime.utc(
      utc.year,
      DateTime.october,
      lastThursdayOctober,
      21,
    );

    return !utc.isBefore(dstStartUtc) && utc.isBefore(dstEndUtc);
  }

  /// Returns the UTC offset of [timeZone] at [utcInstant].
  static Duration venueOffsetForUtc(DateTime utcInstant, {String? timeZone}) {
    final tz = (timeZone == null || timeZone.trim().isEmpty)
        ? defaultTimeZone
        : timeZone.trim();
    switch (tz) {
      case 'Africa/Cairo':
        return isEgyptDstUtc(utcInstant)
            ? const Duration(hours: 3)
            : const Duration(hours: 2);
      case 'UTC':
      case 'Etc/UTC':
        return Duration.zero;
      case 'Asia/Riyadh':
      case 'Asia/Kuwait':
      case 'Asia/Qatar':
      case 'Asia/Bahrain':
        return const Duration(hours: 3);
      case 'Asia/Dubai':
      case 'Asia/Muscat':
        return const Duration(hours: 4);
      default:
        return isEgyptDstUtc(utcInstant)
            ? const Duration(hours: 3)
            : const Duration(hours: 2);
    }
  }

  /// Converts an instant into a UTC-flagged wall-clock [DateTime] whose
  /// `year`, `month`, `day`, `hour`, `minute`, `second` reflect the venue's
  /// local clock regardless of the device's OS timezone.
  static DateTime toVenueWallClock(DateTime instant, {String? timeZone}) {
    final utc = instant.toUtc();
    return utc.add(venueOffsetForUtc(utc, timeZone: timeZone));
  }

  /// Converts a venue wall-clock date & time into an exact UTC [DateTime].
  static DateTime venueWallClockToUtc(
    int year,
    int month,
    int day,
    int hour,
    int minute, {
    int second = 0,
    String? timeZone,
  }) {
    final wallAsUtc = DateTime.utc(year, month, day, hour, minute, second);
    final initialOffset = venueOffsetForUtc(
      wallAsUtc.subtract(const Duration(hours: 2)),
      timeZone: timeZone,
    );
    final candidateUtc = wallAsUtc.subtract(initialOffset);
    final verifiedOffset = venueOffsetForUtc(candidateUtc, timeZone: timeZone);
    return wallAsUtc.subtract(verifiedOffset);
  }

  /// Converts a venue wall-clock date & time directly into a UTC ISO-8601
  /// string suitable for `timestamptz` RPC parameters.
  static String venueWallClockToUtcTimestamptz(
    int year,
    int month,
    int day,
    int hour,
    int minute, {
    int second = 0,
    String? timeZone,
  }) => toUtcTimestamptz(
    venueWallClockToUtc(
      year,
      month,
      day,
      hour,
      minute,
      second: second,
      timeZone: timeZone,
    ),
  );
}
