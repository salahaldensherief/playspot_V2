import 'dart:async';
import 'dart:convert';

import 'package:dartz/dartz.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/utils/app_logger.dart';
import 'package:playspot/core/datasources/local/app_cache_local_data_source.dart';
import 'package:playspot/core/di.dart';
import 'package:playspot/core/error/failures.dart';
import 'package:playspot/core/utils/repository_helper.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import 'package:playspot/features/booking/data/models/booking_price_quote_model.dart';
import 'package:playspot/features/booking/data/models/lounge_price_range_model.dart';
import 'package:playspot/features/booking/data/models/room_slot_price_model.dart';
import 'package:playspot/features/booking/domain/entities/booking_price_quote.dart';
import 'package:playspot/features/booking/domain/entities/lounge_price_range.dart';
import 'package:playspot/features/booking/domain/entities/room_slot_price.dart';
import 'package:playspot/features/booking/domain/repositories/booking_repository.dart';
import 'package:playspot/features/booking/data/datasources/remote/booking_remote_data_source.dart';
import 'package:playspot/features/my_bookings/data/models/booking_model.dart';

class BookingRepositoryImpl with RepositoryHelper implements BookingRepository {
  final BookingRemoteDataSource _remoteDataSource;

  BookingRepositoryImpl(this._remoteDataSource);

  @override
  Future<Either<Failure, List<Map<String, dynamic>>>> getRoomBookingsForDate(
    String loungeId,
    DateTime date, {
    String? roomId,
  }) async {
    return await callRepository(
      () => _remoteDataSource.getRoomBookingsForDate(
        loungeId,
        date,
        roomId: roomId,
      ),
    );
  }

  @override
  Future<Either<Failure, bool>> checkRoomAvailability({
    required String roomId,
    required DateTime startTime,
    required DateTime endTime,
  }) async {
    return await callRepository(
      () => _remoteDataSource.checkRoomAvailability(
        roomId: roomId,
        startTime: startTime,
        endTime: endTime,
      ),
    );
  }

  @override
  Future<Either<Failure, Map<String, dynamic>>> acquireBookingHold({
    required List<String> roomIds,
    required DateTime startTime,
    required DateTime endTime,
    int holdMinutes = 10,
  }) async {
    return await callRepository(
      () => _remoteDataSource.acquireBookingHold(
        roomIds: roomIds,
        startTime: startTime,
        endTime: endTime,
        holdMinutes: holdMinutes,
      ),
    );
  }

  @override
  Future<Either<Failure, void>> releaseBookingHold(String holdToken) async {
    return await callRepository<void>(
      () => _remoteDataSource.releaseBookingHold(holdToken),
    );
  }

  @override
  Future<Either<Failure, Map<String, dynamic>>> quoteBookingCheckout({
    required String holdToken,
    required List<Map<String, dynamic>> roomRequests,
    required List<Map<String, dynamic>> extraItems,
    String? voucherCode,
  }) async {
    return await callRepository(
      () => _remoteDataSource.quoteBookingCheckout(
        holdToken: holdToken,
        roomRequests: roomRequests,
        extraItems: extraItems,
        voucherCode: voucherCode,
      ),
    );
  }

  @override
  Future<Either<Failure, Map<String, dynamic>>> createBookingCheckout({
    required String holdToken,
    required List<Map<String, dynamic>> roomRequests,
    required List<Map<String, dynamic>> extraItems,
    String? voucherCode,
    required String paymentMethod,
    String? senderWalletPhone,
    String? receiptUrl,
    String? transactionReference,
  }) async {
    try {
      final res = await _remoteDataSource.createBookingCheckout(
        holdToken: holdToken,
        roomRequests: roomRequests,
        extraItems: extraItems,
        voucherCode: voucherCode,
        paymentMethod: paymentMethod,
        senderWalletPhone: senderWalletPhone,
        receiptUrl: receiptUrl,
        transactionReference: transactionReference,
      );
      return Right(res);
    } on Object catch (e) {
      if (_isPriceChangedError(e)) {
        final parsed = _extractPriceChangeAmounts(e);
        final oldPrice = parsed.$1 ?? 0.0;
        var newPrice = parsed.$2 ?? 0.0;
        if (newPrice <= 0) {
          try {
            final freshQuote = await _remoteDataSource.quoteBookingCheckout(
              holdToken: holdToken,
              roomRequests: roomRequests,
              extraItems: extraItems,
              voucherCode: voucherCode,
            );
            newPrice = (freshQuote['final_total'] as num?)?.toDouble() ?? 0.0;
          } on Object catch (_) {
            // Fall through so CheckoutCubit can still supply/resolve amounts.
          }
        }
        // Q-09: Invalidate cached room/menu prices on price-change rejection
        if (sl.isRegistered<AppCacheLocalDataSource>()) {
          final cache = sl<AppCacheLocalDataSource>();
          final loungeIds = roomRequests
              .map((r) => r['lounge_id']?.toString())
              .whereType<String>()
              .where((id) => id.isNotEmpty)
              .toSet();
          for (final id in loungeIds) {
            unawaited(cache.invalidateLoungeRooms(id));
            unawaited(cache.invalidateLoungeMenu(id));
          }
        }
        return Left(
          PriceChangedFailure(
            message: AppStrings.priceUpdatedDesc,
            oldPrice: oldPrice,
            newPrice: newPrice,
          ),
        );
      }
      if (e is PostgrestException) {
        AppLogger.warning(
          'BookingRepositoryImpl.createBookingCheckout unhandled PostgrestException code=${e.code}: ${e.message}',
        );
      }
      return await callRepository(() => throw e);
    }
  }

  static const Set<String> _priceChangedCodes = {
    'P0409',
    'PRICE_CHANGED',
    'CHECKOUT_PRICE_CHANGED',
    'BOOKING_PRICE_CHANGED',
  };

  bool _isPriceChangedError(Object error) {
    if (error is! PostgrestException) return false;
    final code = error.code?.trim().toUpperCase() ?? '';
    if (_priceChangedCodes.contains(code)) {
      return true;
    }
    final detailCode = _extractDetailsPayload(
      error,
    )?['code']?.toString().trim().toUpperCase();
    if (detailCode != null && _priceChangedCodes.contains(detailCode)) {
      return true;
    }
    return false;
  }

  Map<String, dynamic>? _extractDetailsPayload(PostgrestException error) {
    final details = error.details;
    if (details is Map) {
      return Map<String, dynamic>.from(details);
    }
    if (details is String && details.trim().startsWith('{')) {
      try {
        final decoded = jsonDecode(details);
        if (decoded is Map) {
          return Map<String, dynamic>.from(decoded);
        }
      } on Object catch (_) {}
    }
    return null;
  }

  (double?, double?) _extractPriceChangeAmounts(Object error) {
    Map<String, dynamic>? payload;
    if (error is PostgrestException) {
      final details = error.details;
      if (details is Map) {
        payload = Map<String, dynamic>.from(details);
      } else if (details is String && details.trim().startsWith('{')) {
        try {
          final decoded = jsonDecode(details);
          if (decoded is Map) {
            payload = Map<String, dynamic>.from(decoded);
          }
        } on Object catch (_) {}
      }
    }
    if (payload == null) return (null, null);
    final oldVal =
        (payload['old_price'] ??
                payload['old_total'] ??
                payload['previous_total'])
            as num?;
    final newVal =
        (payload['new_price'] ?? payload['new_total'] ?? payload['final_total'])
            as num?;
    return (oldVal?.toDouble(), newVal?.toDouble());
  }

  @override
  Future<Either<Failure, String?>> findRecentUserBookingId({
    required String userId,
    required String roomId,
    required DateTime date,
    Duration window = const Duration(minutes: 10),
  }) {
    return callRepository(
      () => _remoteDataSource.findRecentUserBookingId(
        userId: userId,
        roomId: roomId,
        date: date,
        window: window,
      ),
    );
  }

  @override
  Future<Either<Failure, BookingPriceQuote>> quoteBookingPrice({
    required String roomId,
    required String date,
    required String startTime,
    required String endTime,
    String playMode = 'single',
    int extraControllers = 0,
    String? couponCode,
  }) async {
    return await callRepository<BookingPriceQuote>(() async {
      final res = await _remoteDataSource.quoteBookingPrice(
        roomId: roomId,
        date: date,
        startTime: startTime,
        endTime: endTime,
        playMode: playMode,
        extraControllers: extraControllers,
        couponCode: couponCode,
      );
      return BookingPriceQuoteModel.fromJson(res);
    });
  }

  @override
  Future<Either<Failure, List<RoomSlotPrice>>> getRoomSlotsWithPrices({
    required String roomId,
    required String date,
  }) async {
    return await callRepository<List<RoomSlotPrice>>(() async {
      final rawList = await _remoteDataSource.getRoomSlotsWithPrices(
        roomId: roomId,
        date: date,
      );
      final slots = rawList
          .map((json) => RoomSlotPriceModel.fromJson(json))
          // Rule requirement: filter out unpriced slots (hourlyRate <= 0)
          .where((slot) => slot.isValidPriced)
          .toList();
      return slots;
    });
  }

  @override
  Future<Either<Failure, LoungePriceRange>> getLoungePriceRange(
    String loungeId,
  ) async {
    return await callRepository<LoungePriceRange>(() async {
      final res = await _remoteDataSource.getLoungePriceRange(loungeId);
      return LoungePriceRangeModel.fromJson(res);
    });
  }

  @override
  Future<Either<Failure, void>> attachBookingReceipt({
    required String bookingId,
    required String receiptPath,
  }) async {
    return await callRepository<void>(
      () => _remoteDataSource.attachBookingReceipt(
        bookingId: bookingId,
        receiptPath: receiptPath,
      ),
    );
  }

  @override
  Stream<BookingModel> watchBookingStatus(String bookingId) {
    return _remoteDataSource.streamBookingStatus(bookingId);
  }

  @override
  Future<Either<Failure, void>> extendSession({
    required String bookingId,
    required int additionalMinutes,
    required double additionalCost,
  }) async {
    return await callRepository(
      () => _remoteDataSource.extendSession(
        bookingId: bookingId,
        additionalMinutes: additionalMinutes,
        additionalCost: additionalCost,
      ),
    );
  }

  @override
  Future<Either<Failure, void>> requestExtension({
    required String bookingId,
    required int requestedMinutes,
  }) async {
    return await callRepository<void>(
      () => _remoteDataSource.requestExtension(
        bookingId: bookingId,
        requestedMinutes: requestedMinutes,
      ),
    );
  }

  @override
  Future<Either<Failure, void>> callStaff({
    required String loungeId,
    required String bookingId,
    required String reason,
    required String note,
  }) async {
    return await callRepository(
      () => _remoteDataSource.callStaff(
        loungeId: loungeId,
        bookingId: bookingId,
        reason: reason,
        note: note,
      ),
    );
  }

  @override
  Future<Either<Failure, void>> placeCanteenOrder({
    required String bookingId,
    required String loungeId,
    required String userId,
    required List<Map<String, dynamic>> items,
    required double totalPrice,
    required String note,
  }) async {
    return await callRepository(
      () => _remoteDataSource.placeCanteenOrder(
        bookingId: bookingId,
        loungeId: loungeId,
        userId: userId,
        items: items,
        totalPrice: totalPrice,
        note: note,
      ),
    );
  }
}
