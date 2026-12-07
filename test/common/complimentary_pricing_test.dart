import 'dart:convert';

import 'package:acafe_customer/common/models/cart_model.dart';
import 'package:acafe_customer/common/models/product_model.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_cart_totals.dart';
import 'package:acafe_customer/features/pos/domain/pos_receipt_history.dart';
import 'package:acafe_customer/helper/complimentary_helper.dart';
import 'package:acafe_customer/helper/product_helper.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/complimentary_product.dart';

typedef Pick = ({double price, bool complimentary, int units});

Pick p(double price, {bool free = true, int units = 1}) =>
    (price: price, complimentary: free, units: units);

void main() {
  // The cases of the server's tests/Unit/ComplimentaryAllowanceTest.php.
  group('the same answers as the server', () {
    final Map<String, (int, List<Pick>, List<int>)> cases = {
      'limit 0': (0, [p(1.1), p(1.5)], [0, 0]),
      'negative limit': (-2, [p(1.1)], [0]),
      'fewer than the limit': (3, [p(1.1), p(1.5)], [1, 1]),
      'exactly the limit': (3, [p(1.1), p(1.5), p(2)], [1, 1, 1]),
      'more than the limit': (3, [p(1.1), p(1.5), p(2), p(1.25), p(3)], [1, 1, 1, 0, 0]),
      'order decides, not price': (1, [p(1), p(5)], [1, 0]),
      'normal options use nothing': (
        2,
        [p(1.5, free: false), p(1.1), p(4, free: false), p(1.1), p(1.1)],
        [0, 1, 0, 1, 0]
      ),
      'three portions, limit two': (2, [p(1.1, units: 3)], [2]),
      'portions across options': (3, [p(1, units: 2), p(2, units: 2), p(3)], [2, 1, 0]),
      'no complimentary options': (3, [p(1, free: false), p(2, free: false)], [0, 0]),
      'zero price uses nothing': (1, [p(0), p(2)], [0, 1]),
      'zero prices in between': (2, [p(2), p(0), p(2), p(0, units: 3), p(2)], [1, 0, 1, 0, 0]),
      'negative units': (2, [p(1, units: -3), p(1)], [0, 1]),
    };
    cases.forEach((name, c) {
      test(name, () => expect(ComplimentaryHelper.freeUnits(c.$1, c.$2), c.$3));
    });
  });

  test('option picks: the first two in menu order are free', () {
    final Variation group = complimentaryProduct().variations!.first;
    expect(ComplimentaryHelper.freeOptions(group, [true, true, true, true]),
        [true, true, false, false]);
    expect(ComplimentaryHelper.variationPrice(group, [true, true, true, true]),
        closeTo(2.90, 1e-9));
    expect(ComplimentaryHelper.variationPrice(group, [false, false, true, false]), 0);
    expect(ComplimentaryHelper.variationPrice(group, [false, false, false, false]), 0);
  });

  group('cart totals', () {
    CartModel line({int quantity = 1, bool sold = false, bool free = true}) =>
        CartModel(10, 10, const [], 0, quantity, 0,
            [AddOn(id: 1, quantity: 3), AddOn(id: 2, quantity: 1), AddOn(id: 4, quantity: 1)],
            complimentaryProduct(free: free), const [], isSold: sold);

    test('partly free add-on, per unit, times the quantity', () {
      expect(kioskLineUnitPrice(line()), closeTo(12.60, 1e-9));
      expect(kioskLineTotal(line(quantity: 2)), closeTo(25.20, 1e-9));
      expect(kioskLineOriginalTotal(line(quantity: 2)), closeTo(25.20, 1e-9));
      expect(kioskLineTotal(line(quantity: 2).copyWithQuantity(1)), closeTo(12.60, 1e-9));
    });

    test('without Free nothing changes', () {
      expect(kioskLineUnitPrice(line(free: false)), closeTo(14.80, 1e-9));
    });

    test('a deal component keeps its own allowance', () {
      final deal = CartModel.deal(dealId: 1, title: 'Deal', bundlePrice: 8,
          originalPrice: 10, components: [line(), line()]);
      expect(kioskLineTotal(deal), closeTo(8 + 2.60 * 2, 1e-9));
    });

    test('a sold line is never discounted a second time', () {
      expect(kioskLineUnitPrice(line(sold: true)), closeTo(14.80, 1e-9));
      expect(line(sold: true).copyWithQuantity(1).isSold, isTrue);
    });
  });

  test('add-on Free survives the menu cache and the saved cart', () {
    final product = Product.fromJson(
        jsonDecode(jsonEncode(complimentaryProduct().toJson())) as Map<String, dynamic>);
    final group = product.addOnGroups!.first;
    expect(group.freeLimit, 2);
    expect([for (final a in group.addons) a.isComplimentary], [true, true, false, false]);
    final plain = jsonEncode(complimentaryProduct(free: false).toJson());
    expect(plain.contains('free_limit') || plain.contains('is_complimentary'), isFalse);
  });

  test('a default add-on is never complimentary', () {
    expect(AddOns(id: 1, price: 1, isDefault: true, isComplimentary: true).isComplimentary, isFalse);
  });

  test('turning Free on refreshes an open customise screen', () {
    expect(ProductHelper.catalogModifierSignature(complimentaryProduct()),
        isNot(ProductHelper.catalogModifierSignature(complimentaryProduct(free: false))));
  });

  test('a receipt line is marked as sold', () {
    // Guards the flag that stops a past sale being made free twice.
    final source = posReceiptLineForTest({
      'product_details': complimentaryProduct().toJson(),
      'price': 10, 'quantity': 1, 'add_on_ids': [1], 'add_on_qtys': [1],
    });
    expect(source!.isSold, isTrue);
  });
}
