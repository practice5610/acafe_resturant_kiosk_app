import 'package:acafe_customer/features/kiosk/domain/kiosk_order_quote.dart';
import 'package:flutter_test/flutter_test.dart';

/// `kiosk/order/quote`: the server's total for the cart, asked BEFORE the card
/// is charged (backend docs/payments/kiosk-total-check-plan.md).
void main() {
  group('KioskQuote.fromReply', () {
    test('reads the total and quote id', () {
      final q = KioskQuote.fromReply(200, {
        'subtotal': 13.5,
        'total': 14.5,
        'currency': 'USD',
        'quote_id': 'q-1',
      });
      expect(q.ok, isTrue);
      expect(q.total, 14.5);
      expect(q.quoteId, 'q-1');
    });

    test('a total sent as a string still reads', () {
      expect(KioskQuote.fromReply(200, {'total': '9.00', 'quote_id': 'q'}).total, 9.0);
    });

    test('the backend error code and message come through', () {
      final q = KioskQuote.fromReply(403, {
        'errors': [
          {'code': 'stock', 'message': 'stock limit exceeded'}
        ]
      });
      expect(q.ok, isFalse);
      expect(q.code, 'stock');
      expect(q.message, 'stock limit exceeded');
    });

    test('no reply (network) is not ok and has no code', () {
      final q = KioskQuote.fromReply(null, const {});
      expect(q.ok, isFalse);
      expect(q.code, isNull);
    });

    test('a 200 without a quote id is not ok', () {
      expect(KioskQuote.fromReply(200, {'total': 5}).ok, isFalse);
    });
  });

  group('differsFrom', () {
    final q = KioskQuote.fromReply(200, {'total': 10.00, 'quote_id': 'q'});

    test('rounding (up to 0.02) is not a change', () {
      expect(q.differsFrom(10.02), isFalse);
      expect(q.differsFrom(9.98), isFalse);
    });

    test('more than 0.02 is a change, either way', () {
      expect(q.differsFrom(10.03), isTrue);
      expect(q.differsFrom(9.50), isTrue);
    });
  });
}
