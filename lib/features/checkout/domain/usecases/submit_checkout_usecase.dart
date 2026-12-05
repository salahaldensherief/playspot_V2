import 'package:dartz/dartz.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:playspot/core/error/failures.dart';
import 'package:playspot/features/booking/data/models/booking_params.dart';
import '../repositories/checkout_repository.dart';
import '../services/checkout_payload_builder.dart';

class SubmitCheckoutUseCase {
  final CheckoutRepository _repository;

  const SubmitCheckoutUseCase(this._repository);

  Future<Either<Failure, Map<String, dynamic>>> createCheckout({
    required String holdToken,
    required CheckoutParams params,
    required String paymentMethod,
    String? activityQuoteId,
    String? voucherCode,
    String? senderWalletPhone,
    String? transactionReference,
  }) {
    final cleanVoucher = voucherCode?.trim().toUpperCase();
    return _repository.createBookingCheckout(
      holdToken: holdToken,
      roomRequests: CheckoutPayloadBuilder.buildRoomRequests(
        params,
        confirming: true,
        activityQuoteId: activityQuoteId,
      ),
      extraItems: CheckoutPayloadBuilder.buildExtraItems(params),
      voucherCode: cleanVoucher == null || cleanVoucher.isEmpty
          ? null
          : cleanVoucher,
      paymentMethod: paymentMethod,
      senderWalletPhone: senderWalletPhone,
      transactionReference: transactionReference,
    );
  }

  Future<Either<Failure, void>> uploadAndAttachProof({
    required String bookingId,
    required XFile receiptFile,
  }) {
    return _repository.uploadAndAttachPaymentProof(
      bookingId: bookingId,
      receiptFile: receiptFile,
    );
  }

  Future<Either<Failure, String?>> reconcileRecentBooking({
    required CheckoutParams params,
    Duration window = const Duration(minutes: 10),
  }) async {
    if (params.rooms.isEmpty) {
      return const Right(null);
    }
    return _repository.findRecentUserBookingId(
      roomId: params.rooms.first.id,
      date: params.date,
      window: window,
    );
  }
}
