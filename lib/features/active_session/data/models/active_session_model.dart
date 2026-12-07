import 'package:playspot/art_core/utils/app_logger.dart';
import '../../domain/entities/active_session.dart';
import '../../domain/entities/order_item.dart';
import 'order_item_model.dart';
import 'package:timezone/data/latest_all.dart' as timezone_data;
import 'package:timezone/timezone.dart' as tz;

class ActiveSessionModel extends ActiveSession {
  const ActiveSessionModel({
    required super.bookingId,
    required super.loungeId,
    required super.loungeName,
    required super.roomName,
    required super.deviceName,
    required super.startTime,
    required super.endTime,
    required super.basePrice,
    super.extensionsPrice = 0.0,
    super.orders = const [],
    required super.status,
    super.isOpenTime,
    super.openTimePricingSnapshot,
    super.extensionStatus,
    super.requestedExtensionMinutes,
    super.openTimeEndedAt,
    super.serverClockOffset,
  });

  factory ActiveSessionModel.fromEntity(ActiveSession entity) {
    return ActiveSessionModel(
      bookingId: entity.bookingId,
      loungeId: entity.loungeId,
      loungeName: entity.loungeName,
      roomName: entity.roomName,
      deviceName: entity.deviceName,
      startTime: entity.startTime,
      endTime: entity.endTime,
      basePrice: entity.basePrice,
      extensionsPrice: entity.extensionsPrice,
      orders: entity.orders,
      status: entity.status,
      isOpenTime: entity.isOpenTime,
      openTimePricingSnapshot: entity.openTimePricingSnapshot,
      extensionStatus: entity.extensionStatus,
      requestedExtensionMinutes: entity.requestedExtensionMinutes,
      openTimeEndedAt: entity.openTimeEndedAt,
      serverClockOffset: entity.serverClockOffset,
    );
  }

  @override
  ActiveSessionModel copyWith({
    String? bookingId,
    String? loungeId,
    String? loungeName,
    String? roomName,
    String? deviceName,
    DateTime? startTime,
    DateTime? endTime,
    double? basePrice,
    double? extensionsPrice,
    List<OrderItem>? orders,
    String? status,
    bool? isOpenTime,
    Map<String, dynamic>? openTimePricingSnapshot,
    String? extensionStatus,
    int? requestedExtensionMinutes,
    DateTime? openTimeEndedAt,
    Duration? serverClockOffset,
  }) {
    return ActiveSessionModel(
      bookingId: bookingId ?? this.bookingId,
      loungeId: loungeId ?? this.loungeId,
      loungeName: loungeName ?? this.loungeName,
      roomName: roomName ?? this.roomName,
      deviceName: deviceName ?? this.deviceName,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      basePrice: basePrice ?? this.basePrice,
      extensionsPrice: extensionsPrice ?? this.extensionsPrice,
      orders: orders ?? this.orders,
      status: status ?? this.status,
      isOpenTime: isOpenTime ?? this.isOpenTime,
      openTimePricingSnapshot:
          openTimePricingSnapshot ?? this.openTimePricingSnapshot,
      extensionStatus: extensionStatus ?? this.extensionStatus,
      requestedExtensionMinutes:
          requestedExtensionMinutes ?? this.requestedExtensionMinutes,
      openTimeEndedAt: openTimeEndedAt ?? this.openTimeEndedAt,
      serverClockOffset: serverClockOffset ?? this.serverClockOffset,
    );
  }

  factory ActiveSessionModel.fromJson(Map<String, dynamic> json) {
    final loungeData = json['lounges'] as Map<String, dynamic>?;
    final roomData = json['rooms'] as Map<String, dynamic>?;

    final loungeName =
        loungeData?['name']?.toString() ??
        json['lounge_name']?.toString() ??
        json['loungeName']?.toString() ??
        '';

    final roomName =
        roomData?['name_en'] ??
        roomData?['name'] ??
        json['room_name']?.toString() ??
        json['roomName']?.toString() ??
        '';

    // 1. Calculate Start Time (Convert UTC to Local)
    final startTime = _parseStartTime(json);

    // 2. Read Duration Minutes from Supabase
    final rawDuration =
        json['duration_minutes'] ??
        json['duration'] ??
        json['booking_duration'] ??
        json['play_duration'];

    int durationMins = 0;
    if (rawDuration is num) {
      durationMins = rawDuration.toInt();
    } else if (rawDuration is String) {
      durationMins = int.tryParse(rawDuration) ?? 0;
    }

    if (durationMins == 0 && json['duration_hours'] != null) {
      final hours = (json['duration_hours'] as num?)?.toDouble();
      if (hours != null) {
        durationMins = (hours * 60).round();
      }
    }

    // 3. Fallback calculation if duration_minutes is missing in DB:
    // Compute duration from total_price / room_price (or hourly rate)
    final totalPrice =
        (json['total_price'] as num?)?.toDouble() ??
        (json['base_price'] as num?)?.toDouble() ??
        0.0;
    final roomPrice =
        (json['room_price'] as num?)?.toDouble() ??
        (json['hourly_rate'] as num?)?.toDouble() ??
        (roomData?['hourly_rate_single'] as num?)?.toDouble() ??
        0.0;

    if (json['is_open_time'] != true &&
        durationMins == 0 &&
        totalPrice > 0 &&
        roomPrice > 0) {
      durationMins = ((totalPrice / roomPrice) * 60).round();
    }

    // 4. Read Extended / Added Minutes
    final addedMins =
        (json['extended_minutes'] as num?)?.toInt() ??
        (json['added_minutes'] as num?)?.toInt() ??
        0;

    // The booked end is updated by the server when an extension is approved.
    // S-04: When actual_start_time / open_time_started_at is present on a fixed
    // session, anchor endTime to startTime + duration_minutes so a late start
    // gives the customer their full duration.
    final hasActualStart =
        json['actual_start_time'] != null ||
        json['open_time_started_at'] != null ||
        json['checked_in_at'] != null;
    final DateTime endTime;
    if (json['is_open_time'] != true && hasActualStart && durationMins > 0) {
      endTime = startTime.add(Duration(minutes: durationMins));
    } else {
      final rawScheduledEnd = json['scheduled_end_utc']?.toString().trim();
      final parsedScheduledEnd =
          (rawScheduledEnd != null && rawScheduledEnd.isNotEmpty)
          ? DateTime.tryParse(rawScheduledEnd)?.toLocal()
          : null;
      endTime =
          parsedScheduledEnd ??
          _parseEndTimeFallback(
            json,
            startTime,
            fallbackMinutes: json['is_open_time'] == true
                ? durationMins
                : (durationMins > 0 ? durationMins : 30 + addedMins),
          );
    }

    // S-04: Derive server clock offset from server_now_utc so countdowns do not
    // depend on the device's local clock accuracy.
    Duration serverClockOffset = Duration.zero;
    final rawServerNow = json['server_now_utc']?.toString().trim();
    if (rawServerNow != null && rawServerNow.isNotEmpty) {
      final parsedServerNow = DateTime.tryParse(rawServerNow);
      if (parsedServerNow != null) {
        final referenceDeviceNow = (json['_fetched_at_utc'] is DateTime
            ? (json['_fetched_at_utc'] as DateTime).toUtc()
            : DateTime.now().toUtc());
        serverClockOffset = parsedServerNow.toUtc().difference(
          referenceDeviceNow,
        );
      }
    }

    // S-03: Build orders from ONE authoritative source so canteen items written
    // to both booking_items and canteen_order_items are never double-counted.
    final List<OrderItemModel> parsedOrders = [];

    final bookingItems =
        json['items'] as List? ?? json['booking_items'] as List?;
    if (bookingItems != null && bookingItems.isNotEmpty) {
      for (var item in bookingItems) {
        if (item is Map) {
          try {
            parsedOrders.add(
              OrderItemModel.fromJson(Map<String, dynamic>.from(item)),
            );
          } on Object catch (e) {
            AppLogger.debug('[ActiveSessionModel] Skipped booking item: $e');
          }
        }
      }
    }

    final canteenOrders = json['canteen_orders'] as List?;
    if (parsedOrders.isEmpty &&
        canteenOrders != null &&
        canteenOrders.isNotEmpty) {
      for (var cOrder in canteenOrders) {
        if (cOrder is! Map) continue;
        final String? orderStatus = cOrder['status']?.toString();
        final cItems =
            cOrder['items'] as List? ?? cOrder['canteen_order_items'] as List?;
        if (cItems != null) {
          for (var item in cItems) {
            if (item is Map) {
              try {
                final map = Map<String, dynamic>.from(item);
                if (map['status'] == null && orderStatus != null) {
                  map['status'] = orderStatus;
                }
                parsedOrders.add(OrderItemModel.fromJson(map));
              } on Object catch (e) {
                AppLogger.debug(
                  '[ActiveSessionModel] Skipped canteen item: $e',
                );
              }
            }
          }
        }
      }
    }

    // Calculate Room Base Price (excluding add-ons)
    double roomBasePrice =
        (json['room_price'] as num?)?.toDouble() ??
        (json['room_subtotal'] as num?)?.toDouble() ??
        (json['discounted_room_price'] as num?)?.toDouble() ??
        (json['base_price'] as num?)?.toDouble() ??
        0.0;

    final double rawTotalPrice =
        (json['total_price'] as num?)?.toDouble() ?? 0.0;

    if (roomBasePrice == 0.0 && rawTotalPrice > 0) {
      final double ordersSum = parsedOrders
          .where((o) => o.isCommittedCharge)
          .fold(0.0, (sum, o) => sum + o.total);
      roomBasePrice = (rawTotalPrice - ordersSum).clamp(0.0, double.infinity);
    }

    DateTime? openTimeEndedAt;
    if (json['is_open_time'] == true) {
      final rawOpenEnd =
          json['open_time_ended_at'] ?? json['open_time_closed_at'];
      if (rawOpenEnd != null && rawOpenEnd.toString().isNotEmpty) {
        final parsed = DateTime.tryParse(rawOpenEnd.toString().trim());
        if (parsed != null) {
          final local = _asLoungeTime(json, parsed);
          if (!local.isBefore(startTime)) openTimeEndedAt = local;
        }
      }
    }

    return ActiveSessionModel(
      bookingId: json['id']?.toString() ?? '',
      loungeId: json['lounge_id']?.toString() ?? '',
      loungeName: loungeName,
      roomName: roomName,
      deviceName: json['device_name']?.toString() ?? 'Station',
      startTime: startTime,
      endTime: endTime,
      basePrice: roomBasePrice,
      extensionsPrice: (json['extensions_price'] as num?)?.toDouble() ?? 0.0,
      extensionStatus: json['extension_status']?.toString(),
      requestedExtensionMinutes: (json['requested_extension_minutes'] as num?)
          ?.toInt(),
      orders: parsedOrders,
      status: json['status']?.toString() ?? 'in_progress',
      isOpenTime: json['is_open_time'] == true,
      openTimePricingSnapshot: json['open_time_pricing_snapshot'] is Map
          ? Map<String, dynamic>.from(json['open_time_pricing_snapshot'] as Map)
          : const {},
      openTimeEndedAt: openTimeEndedAt,
      serverClockOffset: serverClockOffset,
    );
  }

  static DateTime _parseStartTime(Map<String, dynamic> json) {
    // S-04: Prefer actual_start_time / open_time_started_at / checked_in_at
    // over scheduled date + start_time so late starts don't cut customer time.
    final actualCandidates = json['is_open_time'] == true
        ? [
            json['open_time_started_at'],
            json['actual_start_time'],
            json['checked_in_at'],
          ]
        : [
            json['actual_start_time'],
            json['open_time_started_at'],
            json['checked_in_at'],
          ];
    for (final raw in actualCandidates) {
      final str = raw?.toString().trim();
      if (str != null && str.isNotEmpty) {
        final parsed = DateTime.tryParse(str);
        if (parsed != null) return parsed.toLocal();
      }
    }

    final rawScheduledStart = json['scheduled_start_utc']?.toString().trim();
    if (rawScheduledStart != null && rawScheduledStart.isNotEmpty) {
      final parsed = DateTime.tryParse(rawScheduledStart);
      if (parsed != null) return parsed.toLocal();
    }
    final rawStartTime = json['start_time'] ?? json['startTime'];
    final dateRaw = json['date'] ?? json['booking_date'];

    if (dateRaw != null &&
        rawStartTime != null &&
        rawStartTime.toString().isNotEmpty) {
      final dateStr = dateRaw.toString().split('T')[0].trim();
      String timeStr = rawStartTime.toString().trim();
      if (timeStr.contains(' ')) {
        final parts = timeStr.split(' ');
        final timeParts = parts[0].split(':');
        int hour = int.parse(timeParts[0]);
        final minute = int.parse(timeParts[1]);
        final isPm = parts[1].toUpperCase() == 'PM';
        if (isPm && hour < 12) hour += 12;
        if (!isPm && hour == 12) hour = 0;
        timeStr =
            "${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}:00";
      }
      final parsed = DateTime.tryParse('${dateStr}T$timeStr');
      if (parsed != null) return _asLoungeTime(json, parsed);
    }

    final rawStartAt = json['start_at'] ?? json['startAt'];
    if (rawStartAt != null && rawStartAt.toString().isNotEmpty) {
      final parsed = DateTime.tryParse(rawStartAt.toString().trim());
      if (parsed != null) return _asLoungeTime(json, parsed);
    }

    if (rawStartTime != null && rawStartTime.toString().contains('T')) {
      final parsed = DateTime.tryParse(rawStartTime.toString().trim());
      if (parsed != null) return _asLoungeTime(json, parsed);
    }

    return DateTime.now();
  }

  static DateTime _parseEndTimeFallback(
    Map<String, dynamic> json,
    DateTime defaultStart, {
    required int fallbackMinutes,
  }) {
    if (json['is_open_time'] == true) {
      // Prioritize authoritative Open Time completion timestamp from backend:
      // 1. open_time_ended_at (explicit database column)
      // 2. open_time_closed_at (historical completion RPC timestamp)
      final rawOpenEnd =
          json['open_time_ended_at'] ?? json['open_time_closed_at'];
      if (rawOpenEnd != null && rawOpenEnd.toString().isNotEmpty) {
        final parsed = DateTime.tryParse(rawOpenEnd.toString().trim());
        if (parsed != null) {
          final local = _asLoungeTime(json, parsed);
          if (!local.isBefore(defaultStart)) return local;
        }
      }

      final isCompleted =
          json['status']?.toString().trim().toLowerCase() == 'completed';
      // If completed and duration/billing minutes are provided by server settlement
      if (isCompleted && fallbackMinutes > 0) {
        return defaultStart.add(Duration(minutes: fallbackMinutes));
      }

      // A generic end_time can remain equal to the start for Open Time and is
      // not authoritative. Without a server end timestamp or settled duration,
      // keep the duration unknown (zero) instead of inventing 30 minutes or a
      // next-day end.
      return defaultStart;
    }

    final rawEndTime = json['end_time'] ?? json['endTime'];
    final dateRaw = json['date'] ?? json['booking_date'];

    if (dateRaw != null &&
        rawEndTime != null &&
        rawEndTime.toString().isNotEmpty) {
      final dateStr = dateRaw.toString().split('T')[0].trim();
      String timeStr = rawEndTime.toString().trim();
      if (timeStr.contains(' ')) {
        final parts = timeStr.split(' ');
        final timeParts = parts[0].split(':');
        int hour = int.parse(timeParts[0]);
        final minute = int.parse(timeParts[1]);
        final isPm = parts[1].toUpperCase() == 'PM';
        if (isPm && hour < 12) hour += 12;
        if (!isPm && hour == 12) hour = 0;
        timeStr =
            "${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}:00";
      }
      final parsed = DateTime.tryParse('${dateStr}T$timeStr');
      if (parsed != null) {
        final local = _asLoungeTime(json, parsed);
        if (local.isAfter(defaultStart)) return local;
        return local.add(const Duration(days: 1));
      }
    }

    final rawEndAt = json['end_at'] ?? json['endAt'];
    if (rawEndAt != null && rawEndAt.toString().isNotEmpty) {
      final parsed = DateTime.tryParse(rawEndAt.toString().trim());
      if (parsed != null) {
        final local = _asLoungeTime(json, parsed);
        if (local.isAfter(defaultStart)) return local;
      }
    }

    if (rawEndTime != null && rawEndTime.toString().contains('T')) {
      final parsed = DateTime.tryParse(rawEndTime.toString().trim());
      if (parsed != null) {
        final local = _asLoungeTime(json, parsed);
        if (local.isAfter(defaultStart)) return local;
      }
    }

    return defaultStart.add(Duration(minutes: fallbackMinutes));
  }

  static bool _timezonesReady = false;

  static DateTime _asLoungeTime(Map<String, dynamic> json, DateTime parsed) {
    if (parsed.isUtc) return parsed.toLocal();
    final lounge = json['lounges'];
    final timezone =
        (lounge is Map ? lounge['timezone'] : null) ?? json['timezone'];
    if (timezone == null || timezone.toString().isEmpty) return parsed;
    try {
      if (!_timezonesReady) {
        timezone_data.initializeTimeZones();
        _timezonesReady = true;
      }
      final location = tz.getLocation(timezone.toString());
      return tz.TZDateTime(
        location,
        parsed.year,
        parsed.month,
        parsed.day,
        parsed.hour,
        parsed.minute,
        parsed.second,
      ).toLocal();
    } on Object catch (e) {
      AppLogger.debug(
        '[ActiveSessionModel] Unrecognized timezone $timezone: $e',
      );
      return parsed;
    }
  }
}
