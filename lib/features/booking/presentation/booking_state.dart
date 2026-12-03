import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:playspot/features/lounge_details/data/models/room_model.dart';
import '../data/models/booking_offer_info.dart';
import '../data/models/booking_params.dart';
import '../domain/entities/booking_price_quote.dart';
import '../domain/entities/room_slot_price.dart';

enum BookingStatus { initial, loading, success, error }

enum PlayMode { single, multi }

class BookingState extends Equatable {
  final Map<String, String> roomActivityIds;
  final BookingStatus status;
  final DateTime selectedDate;
  final TimeOfDay? startTime;
  final int durationMinutes;
  final List<TimeOfDay> bookedTimeSlots;
  final List<RoomSlotPrice> slotPrices;
  final BookingPriceQuote? priceQuote;
  final PlayMode playMode;
  final int extraControllersCount;
  final String? errorMessage;
  final String? holdToken;
  final DateTime? holdExpiresAt;
  final DateTime? heldStartAt;

  const BookingState({
    this.status = BookingStatus.initial,
    this.roomActivityIds = const {},
    required this.selectedDate,
    this.startTime,
    this.durationMinutes = 60,
    this.bookedTimeSlots = const [],
    this.slotPrices = const [],
    this.priceQuote,
    this.playMode = PlayMode.single,
    this.extraControllersCount = 0,
    this.errorMessage,
    this.holdToken,
    this.holdExpiresAt,
    this.heldStartAt,
  });

  BookingState copyWith({
    BookingStatus? status,
    Map<String, String>? roomActivityIds,
    DateTime? selectedDate,
    TimeOfDay? startTime,
    bool clearStartTime = false,
    int? durationMinutes,
    List<TimeOfDay>? bookedTimeSlots,
    List<RoomSlotPrice>? slotPrices,
    BookingPriceQuote? priceQuote,
    bool clearPriceQuote = false,
    PlayMode? playMode,
    int? extraControllersCount,
    String? errorMessage,
    String? holdToken,
    DateTime? holdExpiresAt,
    DateTime? heldStartAt,
    bool clearHold = false,
  }) {
    return BookingState(
      status: status ?? this.status,
      roomActivityIds: roomActivityIds ?? this.roomActivityIds,
      selectedDate: selectedDate ?? this.selectedDate,
      startTime: clearStartTime ? null : (startTime ?? this.startTime),
      durationMinutes: durationMinutes ?? this.durationMinutes,
      bookedTimeSlots: bookedTimeSlots ?? this.bookedTimeSlots,
      slotPrices: slotPrices ?? this.slotPrices,
      priceQuote: clearPriceQuote ? null : (priceQuote ?? this.priceQuote),
      playMode: playMode ?? this.playMode,
      extraControllersCount:
          extraControllersCount ?? this.extraControllersCount,
      errorMessage: errorMessage,
      holdToken: clearHold ? null : (holdToken ?? this.holdToken),
      holdExpiresAt: clearHold ? null : (holdExpiresAt ?? this.holdExpiresAt),
      heldStartAt: clearHold ? null : (heldStartAt ?? this.heldStartAt),
    );
  }

  // Helper method to find a priced slot for a given TimeOfDay
  RoomSlotPrice? getSlotPrice(TimeOfDay time) {
    final startStr =
        "${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}:00";
    try {
      return slotPrices.firstWhere(
        (s) =>
            s.slotStart == startStr ||
            s.slotStart.startsWith(
              "${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}",
            ),
      );
    } catch (_) {
      return null;
    }
  }

  // ─── Price & Logic Calculations ──────────────────────────────
  BookingOfferInfo getOfferInfo(BookingDetailsParams params, bool isArabic) {
    return _offerForRoom(params.room, params, playMode.name, isArabic);
  }

  BookingOfferInfo _offerForRoom(
    RoomModel room,
    BookingDetailsParams params,
    String mode,
    bool isArabic,
  ) {
    final activity = room.activityOptions
        .where((a) => a.id == roomActivityIds[room.id])
        .firstOrNull;
    return BookingOfferInfo.resolve(
      room: room,
      lounge: params.lounge,
      isSinglePlay: mode == 'single',
      isArabic: isArabic,
      hourlyRateOverride: activity == null
          ? null
          : mode == 'multi'
          ? activity.multiRate ?? activity.singleRate
          : activity.singleRate,
    );
  }

  Map<String, dynamic> getCalculatedSubtotals(
    BookingDetailsParams params,
    bool isArabic,
  ) {
    // If dynamic priceQuote exists from server, use its exact server-authoritative numbers!
    final quote = priceQuote;
    if (quote != null &&
        params.rooms.length <= 1 &&
        roomActivityIds.isEmpty) {
      final double serverTotal = quote.total;
      final double roomSub = quote.roomSubtotal;
      final double extraControllersSub = quote.extraControllersAmount;
      final double discountSub = quote.discountAmount;
      final durationHours = durationMinutes / 60.0;

      return {
        'originalRoomSubtotal': roomSub + discountSub,
        'discountedRoomSubtotal': roomSub,
        'roomDiscountAmount': discountSub,
        'addonsTotal': calculateExtrasPrice(params),
        'totalPrice': serverTotal + calculateExtrasPrice(params),
        'originalTotalPrice':
            roomSub +
            discountSub +
            calculateExtrasPrice(params) +
            extraControllersSub,
        'durationHours': durationHours,
        'segments': quote.segments,
        'hasPeak': quote.hasPeak,
        'currency': quote.currency,
        'roomsBreakdown': <Map<String, dynamic>>[
          {
            'room': params.room,
            'roomId': params.room.id,
            'roomName': params.room.getDisplayTitle(isArabic),
            'playMode': playMode == PlayMode.single ? 'single' : 'multi',
            'extraControllers': extraControllersCount,
            'extraControllerPrice': params.room.extraControllerPrice,
            'originalRate': roomSub,
            'appliedRate': roomSub,
            'originalSubtotal': roomSub,
            'discountedSubtotal': roomSub,
            'discountAmount': discountSub,
          },
        ],
      };
    }

    if (params.rooms.length <= 1) {
      final offerInfo = getOfferInfo(params, isArabic);
      final singleSub = Map<String, dynamic>.from(
        offerInfo.calculateSubtotals(
          durationMinutes: durationMinutes,
          extraControllersCount: extraControllersCount,
          extraControllerPrice: params.room.extraControllerPrice,
          extras: params.extras,
        ),
      );
      singleSub['roomsBreakdown'] = <Map<String, dynamic>>[
        {
          'room': params.room,
          'roomId': params.room.id,
          'roomName': params.room.getDisplayTitle(isArabic),
          'playMode': playMode == PlayMode.single ? 'single' : 'multi',
          'extraControllers': extraControllersCount,
          'extraControllerPrice': params.room.extraControllerPrice,
          'originalRate': offerInfo.originalHourlyRate,
          'appliedRate': offerInfo.discountedHourlyRate,
          'originalSubtotal': singleSub['originalRoomSubtotal'] ?? 0.0,
          'discountedSubtotal': singleSub['discountedRoomSubtotal'] ?? 0.0,
          'discountAmount': singleSub['roomDiscountAmount'] ?? 0.0,
        },
      ];
      return singleSub;
    }

    double originalRoomsSubtotal = 0.0;
    double discountedRoomsSubtotal = 0.0;
    double roomDiscountsAmount = 0.0;
    final durationHours = durationMinutes / 60.0;

    final List<Map<String, dynamic>> roomsBreakdown = [];
    for (final r in params.rooms) {
      final mode =
          params.roomPlayModes[r.id] ??
          (r.isOpenArea
              ? (playMode == PlayMode.single ? 'single' : 'multi')
              : 'single');
      final controllers = params.roomExtraControllers[r.id] ?? 0;

      final roomOffer = _offerForRoom(r, params, mode, isArabic);

      final sub = roomOffer.calculateSubtotals(
        durationMinutes: durationMinutes,
        extraControllersCount: controllers,
        extraControllerPrice: r.extraControllerPrice,
        extras: const [],
      );

      originalRoomsSubtotal += sub['originalRoomSubtotal'] ?? 0.0;
      discountedRoomsSubtotal += sub['discountedRoomSubtotal'] ?? 0.0;
      roomDiscountsAmount += sub['roomDiscountAmount'] ?? 0.0;

      roomsBreakdown.add({
        'room': r,
        'roomId': r.id,
        'roomName': r.getDisplayTitle(isArabic),
        'playMode': mode,
        'extraControllers': controllers,
        'extraControllerPrice': r.extraControllerPrice,
        'originalRate': roomOffer.originalHourlyRate,
        'appliedRate': roomOffer.discountedHourlyRate,
        'originalSubtotal': sub['originalRoomSubtotal'] ?? 0.0,
        'discountedSubtotal': sub['discountedRoomSubtotal'] ?? 0.0,
        'discountAmount': sub['roomDiscountAmount'] ?? 0.0,
      });
    }

    final addonsTotal = calculateExtrasPrice(params);
    final totalPrice = discountedRoomsSubtotal + addonsTotal;
    final originalTotalPrice = originalRoomsSubtotal + addonsTotal;

    return {
      'originalRoomSubtotal': originalRoomsSubtotal,
      'discountedRoomSubtotal': discountedRoomsSubtotal,
      'roomDiscountAmount': roomDiscountsAmount,
      'addonsTotal': addonsTotal,
      'totalPrice': totalPrice,
      'originalTotalPrice': originalTotalPrice,
      'durationHours': durationHours,
      'roomsBreakdown': roomsBreakdown,
    };
  }

  double calculateExtrasPrice(BookingDetailsParams params) {
    return params.extras.fold<double>(
      0,
      (sum, item) =>
          sum +
          (((item['price'] as num?)?.toDouble() ?? 0.0) *
              ((item['quantity'] as num?)?.toDouble() ?? 1.0)),
    );
  }

  double calculateAppliedRate(BookingDetailsParams params) {
    final quote = priceQuote;
    if (quote != null && quote.segments.isNotEmpty) {
      return quote.segments.first.rate;
    }
    final offerInfo = BookingOfferInfo.resolve(
      room: params.room,
      lounge: params.lounge,
      isSinglePlay: playMode == PlayMode.single,
      isArabic: true,
    );
    return offerInfo.discountedHourlyRate;
  }

  double calculateOriginalRate(BookingDetailsParams params) {
    final quote = priceQuote;
    if (quote != null && quote.segments.isNotEmpty) {
      return quote.segments.first.baseRate;
    }
    return playMode == PlayMode.single
        ? params.room.hourlyRateSingle
        : params.room.hourlyRateMulti;
  }

  double calculateExtraControllersCharge(BookingDetailsParams params) {
    final quote = priceQuote;
    if (quote != null) {
      return quote.extraControllersAmount;
    }
    return extraControllersCount * params.room.extraControllerPrice;
  }

  double calculateTotalPrice(BookingDetailsParams params) {
    final subtotals = getCalculatedSubtotals(params, true);
    return subtotals['totalPrice'] ?? 0.0;
  }

  double calculateOriginalTotalPrice(BookingDetailsParams params) {
    final subtotals = getCalculatedSubtotals(params, true);
    return subtotals['originalTotalPrice'] ?? 0.0;
  }

  // ─── Smart Localized Duration Formatting ──────────────────────
  String getFormattedDuration(bool isArabic) {
    final hours = durationMinutes ~/ 60;
    final mins = durationMinutes % 60;

    if (isArabic) {
      if (hours > 0 && mins > 0) {
        return '$hours س و $mins د';
      } else if (hours > 0) {
        if (hours == 1) return 'ساعة واحدة';
        if (hours == 2) return 'ساعتان';
        if (hours >= 3 && hours <= 10) return '$hours ساعات';
        return '$hours ساعة';
      } else {
        return '$mins دقيقة';
      }
    } else {
      if (hours > 0 && mins > 0) {
        return '$hours hr $mins min';
      } else if (hours > 0) {
        return hours == 1 ? '1 hour' : '$hours hours';
      } else {
        return '$mins mins';
      }
    }
  }

  @override
  List<Object?> get props => [
    status,
    roomActivityIds,
    selectedDate,
    startTime,
    durationMinutes,
    bookedTimeSlots,
    slotPrices,
    priceQuote,
    playMode,
    extraControllersCount,
    errorMessage,
    holdToken,
    holdExpiresAt,
    heldStartAt,
  ];
}
