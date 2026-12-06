import 'package:flutter_test/flutter_test.dart';
import 'package:playspot/features/lounge_details/data/models/room_model.dart';
import 'package:playspot/features/my_bookings/data/models/booking_model.dart';
import 'package:playspot/features/checkout/presentation/checkout_state.dart';

void main() {
  test(
    'activity rates survive room cache round trip and keep disabled entries hidden',
    () {
      final room = RoomModel.fromJson({
        'id': 'room',
        'hourly_rate_single': 100,
        'activity_pricing': {
          'activities': [
            {
              'activity_id': 'cards',
              'name': 'cards',
              'label': 'كوتشينة',
              'enabled': true,
              'base_hourly_rate_single': 60,
              'base_hourly_rate_multi': 60,
            },
            {
              'activity_id': 'disabled',
              'enabled': false,
              'base_hourly_rate_single': 80,
            },
          ],
        },
      });
      expect(room.hourlyRateSingle, 100);
      expect(room.activityOptions.single.id, 'cards');
      expect(room.activityOptions.single.singleRate, 60);
      expect(
        RoomModel.fromJson(room.toJson()).activityOptions,
        room.activityOptions,
      );
    },
  );
  test(
    'legacy room and booking do not acquire an invented activity or tariff',
    () {
      expect(RoomModel.fromJson({'id': 'old'}).activityOptions, isEmpty);
      final b = BookingModel.fromJson({'id': 'old', 'total_price': 100});
      expect(b.selectedActivityId, isNull);
      expect(b.agreedActivityHourlyRate, isNull);
    },
  );
  test(
    'booking history reads agreed snapshot rather than current room rate',
    () {
      final b = BookingModel.fromJson({
        'id': 'booking',
        'selected_activity_id': 'cards',
        'total_price': 60,
        'rooms': {'hourly_rate_single': 100},
        'pricing_snapshot': {
          'base_rate': 60,
          'effective_hourly_rate': 60,
          'activity': {'activity_id': 'cards', 'label': 'كوتشينة'},
        },
      });
      expect(b.selectedActivityName, 'كوتشينة');
      expect(b.agreedActivityHourlyRate, 60);
      expect(b.totalPrice, 60);
    },
  );
  test('deposit due stays separate from total and collection', () {
    const s = CheckoutState(
      serverQuote: {
        'final_total': 60,
        'reservation_deposit': {'required': true, 'amount': 12},
      },
    );
    expect(s.serverFinalTotal, 60);
    expect(s.serverDeposit, 12);
    expect(s.serverDepositRequired, isTrue);
    expect(s.createdBookingId, isNull);
  });
}
