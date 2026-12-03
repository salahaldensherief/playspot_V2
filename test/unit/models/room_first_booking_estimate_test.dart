import 'package:flutter_test/flutter_test.dart';
import 'package:playspot/features/booking/data/models/booking_params.dart';
import 'package:playspot/features/booking/domain/entities/booking_price_quote.dart';
import 'package:playspot/features/booking/presentation/booking_state.dart';
import 'package:playspot/features/home/data/models/lounge_model.dart';
import 'package:playspot/features/lounge_details/data/models/room_model.dart';
import 'package:playspot/features/lounge_details/presentation/lounge_details/room_rate_presentation.dart';
import 'package:playspot/features/lounge_details/presentation/lounge_details/lounge_details_state.dart';

void main() {
  final a = RoomModel.fromJson({
    'id': 'A',
    'hourly_rate_single': 100,
    'hourly_rate_multi': 120,
    'activity_pricing': {
      'activities': [
        {
          'activity_id': 'cards',
          'label': 'Cards',
          'base_hourly_rate_single': 60,
          'base_hourly_rate_multi': 80,
        },
      ],
    },
  });
  final b = RoomModel.fromJson({'id': 'B', 'hourly_rate_single': 200});
  final lounge = LoungeModel.fromJson({'id': 'lounge'});
  test(
    'activity preview uses existing lounge discount and starting-price label',
    () {
      final discounted = LoungeModel.fromJson({
        'id': 'lounge',
        'has_discount': true,
        'discount_percentage': 20,
      });
      final state = LoungeDetailsState(
        lounge: discounted,
        rooms: [a],
        selectedCategory: 'cards',
      );
      final rate = RoomRatePresentation.fromState(a, state);
      expect(rate.original, 60);
      expect(rate.effective, 48);
      expect(rate.isStartingPrice, isTrue);
    },
  );
  const quote = BookingPriceQuote(
    segments: [],
    roomSubtotal: 90,
    extraControllersAmount: 0,
    discountAmount: 10,
    total: 90,
    hasPeak: false,
    pricingVersion: 1,
  );
  test('one-room server quote cannot replace a multiple-room estimate', () {
    final params = BookingDetailsParams(
      lounge: lounge,
      rooms: [a, b],
      selectedDate: DateTime(2030),
      extras: const [],
    );
    final state = BookingState(selectedDate: DateTime(2030), priceQuote: quote);
    expect(state.getCalculatedSubtotals(params, false)['totalPrice'], 300);
    expect(
      (state.getCalculatedSubtotals(params, false)['roomsBreakdown'] as List)
          .length,
      2,
    );
  });
  test(
    'optional activity estimate60 and extras10 are distinct from base100',
    () {
      final params = BookingDetailsParams(
        lounge: lounge,
        rooms: [a],
        selectedDate: DateTime(2030),
        extras: const [
          {'price': 10, 'quantity': 1},
        ],
      );
      final selected = BookingState(
        selectedDate: DateTime(2030),
        roomActivityIds: const {'A': 'cards'},
      );
      expect(
        selected.getCalculatedSubtotals(
          params,
          false,
        )['discountedRoomSubtotal'],
        60,
      );
      expect(selected.getCalculatedSubtotals(params, false)['totalPrice'], 70);
      final removed = selected.copyWith(roomActivityIds: const {});
      expect(removed.getCalculatedSubtotals(params, false)['totalPrice'], 110);
    },
  );
  test(
    'single server-quoted room still includes separately selected add-ons',
    () {
      final params = BookingDetailsParams(
        lounge: lounge,
        rooms: [a],
        selectedDate: DateTime(2030),
        extras: const [
          {'price': 10, 'quantity': 1},
        ],
      );
      final state = BookingState(
        selectedDate: DateTime(2030),
        priceQuote: quote,
      );
      expect(
        state.getCalculatedSubtotals(params, false)['discountedRoomSubtotal'],
        90,
      );
      expect(state.getCalculatedSubtotals(params, false)['totalPrice'], 100);
    },
  );
}
