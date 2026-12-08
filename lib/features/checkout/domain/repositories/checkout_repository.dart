import 'package:dartz/dartz.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:playspot/core/error/failures.dart';
import 'package:playspot/features/my_bookings/data/models/booking_model.dart';

abstract class CheckoutRepository {
  Future<Either<Failure, int>> getTotalBookingsCount();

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
    String? transactionReference,
  });

  Future<Either<Failure, String?>> findRecentUserBookingId({
    required String roomId,
    required DateTime date,
    Duration window = const Duration(minutes: 10),
  });

  Future<Either<Failure, Map<String, dynamic>>> acquireBookingHold({
    required List<String> roomIds,
    required DateTime startTime,
    required DateTime endTime,
    int holdMinutes = 10,
  });

  Future<Either<Failure, void>> releaseBookingHold(String holdToken);

  Future<Either<Failure, void>> uploadAndAttachPaymentProof({
    required String bookingId,
    required XFile receiptFile,
  });

  Stream<BookingModel> watchBookingStatus(String bookingId);
}
