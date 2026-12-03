import 'package:dartz/dartz.dart';
import 'package:playspot/core/error/failures.dart';
import '../repositories/checkout_repository.dart';

class GetCheckoutBookingsCountUseCase {
  final CheckoutRepository _repository;

  const GetCheckoutBookingsCountUseCase(this._repository);

  Future<Either<Failure, int>> call() => _repository.getTotalBookingsCount();
}
