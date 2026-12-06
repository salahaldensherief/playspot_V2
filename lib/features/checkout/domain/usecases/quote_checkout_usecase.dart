import 'package:dartz/dartz.dart';
import 'package:playspot/core/error/failures.dart';
import 'package:playspot/features/booking/data/models/booking_params.dart';
import '../repositories/checkout_repository.dart';
import '../services/checkout_payload_builder.dart';

class QuoteCheckoutUseCase {
  final CheckoutRepository _repository;

  const QuoteCheckoutUseCase(this._repository);

  Future<Either<Failure, Map<String, dynamic>>> call({
    required String holdToken,
    required CheckoutParams params,
    String? voucherCode,
  }) {
    final cleanVoucher = voucherCode?.trim().toUpperCase();
    return _repository.quoteBookingCheckout(
      holdToken: holdToken,
      roomRequests: CheckoutPayloadBuilder.buildRoomRequests(params),
      extraItems: CheckoutPayloadBuilder.buildExtraItems(params),
      voucherCode: cleanVoucher == null || cleanVoucher.isEmpty
          ? null
          : cleanVoucher,
    );
  }
}
