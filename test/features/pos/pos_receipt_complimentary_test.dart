import 'package:acafe_customer/common/models/product_model.dart';
import 'package:acafe_customer/features/pos/domain/pos_receipt_save_changes_repo.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const message =
      "This receipt has free items and can't be changed on this device. Nothing was changed. Please use an updated device or ask your manager.";

  group('posReceiptRefusalText', () {
    test("returns only the server's sentence from the error body", () {
      expect(
        posReceiptRefusalText({
          'errors': [
            {'code': null, 'message': message},
          ],
        }),
        message,
      );
    });

    test('leaves every other failure to its own wording', () {
      expect(posReceiptRefusalText('Failed to load data'), isNull);
      expect(posReceiptRefusalText(null), isNull);
      expect(posReceiptRefusalText({'errors': []}), isNull);
      expect(posReceiptRefusalText({'errors': [{'code': 'x'}]}), isNull);
    });
  });

  test('the till declares it can price free items on reopen, preview and save', () {
    expect(posReceiptCapabilities, {'supports_complimentary': true});
  });

  group('a sold add-on row', () {
    test('a partly-free one carries its exact total and is marked split', () {
      final a = AddOns.fromJson({'id': 5, 'name': 'Nutella', 'price': 0.3666, 'line_total': 1.1, 'split': true});
      expect(a.isSplit, isTrue);
      expect(a.lineTotal, 1.1);
    });

    test('an ordinary one reads exactly as before', () {
      final a = AddOns.fromJson({'id': 5, 'name': 'Oat milk', 'price': 1.1});
      expect(a.isSplit, isFalse);
      expect(a.lineTotal, isNull);
      expect(a.toJson().containsKey('line_total'), isFalse);
      expect(a.toJson().containsKey('split'), isFalse);
    });
  });
}
