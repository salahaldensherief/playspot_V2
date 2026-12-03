import 'package:playspot/features/my_bookings/data/models/booking_model.dart';
import '../repositories/checkout_repository.dart';

class WatchCheckoutBookingUseCase {
  final CheckoutRepository _repository;

  const WatchCheckoutBookingUseCase(this._repository);

  Stream<BookingModel> call(String bookingId) {
    return _repository.watchBookingStatus(bookingId);
  }
}
