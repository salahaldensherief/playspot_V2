import 'package:dartz/dartz.dart';
import 'package:playspot/core/error/failures.dart';
import 'package:playspot/features/booking/domain/entities/booking_price_quote.dart';
import 'package:playspot/features/booking/domain/entities/lounge_price_range.dart';
import 'package:playspot/features/booking/domain/entities/room_slot_price.dart';
import 'package:playspot/features/my_bookings/data/models/booking_model.dart';

abstract class BookingRepository {
  Future<Either<Failure, List<Map<String, dynamic>>>> getRoomBookingsForDate(
    String loungeId,
    DateTime date, {
    String? roomId,
  });
  Future<Either<Failure, bool>> checkRoomAvailability({
    required String roomId,
    required DateTime startTime,
    required DateTime endTime,
  });
  Future<Either<Failure, Map<String, dynamic>>> acquireBookingHold({
    required List<String> roomIds,
    required DateTime startTime,
    required DateTime endTime,
    int holdMinutes = 10,
  });
  Future<Either<Failure, void>> releaseBookingHold(String holdToken);
  Future<Either<Failure, Map<String, dynamic>>> quoteBookingCheckout({
    required String holdToken,
    required List<Map<String, dynamic>> roomRequests,
    required List<Map<String, dynamic>> extraItems,
    String? voucherCode,
  });
  Future<Either<Failure, Map<String, dynamic>>> createBookingCheckout({
    required String holdToken,
    required List<Map<String, dynamic>> roomRequests,
    required List<Map<String, dynamic>> extraItems,
    String? voucherCode,
    required String paymentMethod,
    String? senderWalletPhone,
    String? receiptUrl,
    String? transactionReference,
  });
  Future<Either<Failure, String?>> findRecentUserBookingId({
    required String userId,
    required String roomId,
    required DateTime date,
    Duration window = const Duration(minutes: 10),
  });
  Future<Either<Failure, BookingPriceQuote>> quoteBookingPrice({
    required String roomId,
    required String date,
    required String startTime,
    required String endTime,
    String playMode = 'single',
    int extraControllers = 0,
    String? couponCode,
  });
  Future<Either<Failure, List<RoomSlotPrice>>> getRoomSlotsWithPrices({
    required String roomId,
    required String date,
  });
  Future<Either<Failure, LoungePriceRange>> getLoungePriceRange(
    String loungeId,
  );
  Future<Either<Failure, void>> attachBookingReceipt({
    required String bookingId,
    required String receiptPath,
  });
  Stream<BookingModel> watchBookingStatus(String bookingId);
  Future<Either<Failure, void>> extendSession({
    required String bookingId,
    required int additionalMinutes,
    required double additionalCost,
  });
  Future<Either<Failure, void>> requestExtension({
    required String bookingId,
    required int requestedMinutes,
  });
  Future<Either<Failure, void>> callStaff({
    required String loungeId,
    required String bookingId,
    required String reason,
    required String note,
  });
  Future<Either<Failure, void>> placeCanteenOrder({
    required String bookingId,
    required String loungeId,
    required String userId,
    required List<Map<String, dynamic>> items,
    required double totalPrice,
    required String note,
  });
}
