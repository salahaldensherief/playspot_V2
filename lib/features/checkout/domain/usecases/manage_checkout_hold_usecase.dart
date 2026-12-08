import 'package:dartz/dartz.dart';
import 'package:playspot/core/error/failures.dart';
import '../repositories/checkout_repository.dart';

class ManageCheckoutHoldUseCase {
  final CheckoutRepository _repository;

  const ManageCheckoutHoldUseCase(this._repository);

  Future<Either<Failure, Map<String, dynamic>>> acquire({
    required List<String> roomIds,
    required DateTime startTime,
    required DateTime endTime,
    int holdMinutes = 10,
  }) {
    return _repository.acquireBookingHold(
      roomIds: roomIds,
      startTime: startTime,
      endTime: endTime,
      holdMinutes: holdMinutes,
    );
  }

  Future<Either<Failure, void>> release(String holdToken) {
    return _repository.releaseBookingHold(holdToken);
  }
}
