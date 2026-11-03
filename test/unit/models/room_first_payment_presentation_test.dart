import 'package:flutter_test/flutter_test.dart';
import 'package:playspot/features/checkout/presentation/checkout_state.dart';
import 'package:playspot/features/booking/data/models/booking_price_quote_model.dart';

void main() {
  test('room-only transfer is the server deposit, not the booking total', () {
    const state = CheckoutState(
      serverQuote: {
        'final_total': 100,
        'reservation_deposit': {'required': true, 'amount': 20},
      },
    );
    expect(state.serverTransferAmount, 20);
  });
  test('invalid required deposit cannot become a full-transfer fallback', () {
    for (final deposit in [null, 0, -1, 101, double.nan, double.infinity]) {
      final state = CheckoutState(
        serverQuote: {
          'final_total': 100,
          'reservation_deposit': {'required': true, 'amount': deposit},
        },
      );
      expect(state.serverTransferAmount, isNull);
    }
  });
  test(
    'legacy full transfer and explicit no-deposit quotes remain compatible',
    () {
      expect(
        const CheckoutState(
          serverQuote: {'final_total': 100},
        ).serverTransferAmount,
        100,
      );
      const postpay = CheckoutState(
        serverQuote: {
          'final_total': 60,
          'payment_after_play_allowed': true,
          'reservation_deposit': {'required': false, 'amount': 0},
        },
      );
      expect(postpay.serverPaymentAfterPlayAllowed, true);
      expect(postpay.serverTransferAmount, 60);
    },
  );
  test('actual interval quotation aliases do not fabricate zero totals', () {
    final quote = BookingPriceQuoteModel.fromJson({
      'final_total': 100,
      'room_subtotal': 100,
      'controllers_amount': 0,
      'has_peak_rates': true,
    });
    expect(quote.total, 100);
    expect(quote.roomSubtotal, 100);
    expect(quote.hasPeak, true);
    expect(
      BookingPriceQuoteModel.fromJson({
        'total': 90,
        'extra_controllers_amount': 10,
      }).total,
      90,
    );
    expect(
      BookingPriceQuoteModel.fromJson({'final_total': 80, 'total': 0}).total,
      80,
    );
  });
  test('missing or invalid total is a failed quotation, not a free room', () {
    for (final total in [null, -1, double.nan, double.infinity, '100']) {
      expect(
        () => BookingPriceQuoteModel.fromJson({'final_total': total}),
        throwsFormatException,
      );
    }
  });
}
