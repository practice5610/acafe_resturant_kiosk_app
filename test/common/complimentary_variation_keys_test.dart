import 'dart:convert';

import 'package:acafe_customer/common/models/cart_model.dart';
import 'package:acafe_customer/common/models/product_model.dart';
import 'package:flutter_test/flutter_test.dart';

/// Complimentary, Step 1: `free_limit` (group) and `is_complimentary` (option)
/// must survive every JSON round trip the app does: the model itself, the
/// POS/kiosk menu disk cache (`jsonEncode(ProductModel.toJson())`) and the saved
/// cart (`CartModel.toJson` carries `product`). A product that does not use the
/// feature must serialise exactly as it did before.
void main() {
  Map<String, dynamic> group({bool marked = true}) => {
        'name': 'Choice of Toppings',
        'heading_text': 'Pick up to 3',
        'type': 'multi',
        'min': 0,
        'max': 3,
        'required': 'off',
        if (marked) 'free_limit': 3,
        'values': [
          {'label': 'Nutella', 'optionPrice': 1.1, if (marked) 'is_complimentary': true},
          {'label': 'Lotus', 'optionPrice': 1.5},
        ],
      };

  Map<String, dynamic> apiProduct({bool marked = true}) => {
        'id': 62,
        'name': 'Poffertjes',
        'price': 24.95,
        'variations': [group(marked: marked)],
        'add_ons': [],
        'add_on_groups': [],
        'category_ids': [],
        'attributes': [],
        'choice_options': [],
        'tax': 0,
        'status': 1,
        'branch_product': {
          'id': 1,
          'product_id': 62,
          'branch_id': 1,
          'price': 24.95,
          'variations': [group(marked: marked)],
        },
      };

  void expectMarked(Variation v, String where) {
    expect(v.freeLimit, 3, reason: '$where: group free_limit');
    expect(v.variationValues![0].isComplimentary, isTrue, reason: '$where: Nutella');
    expect(v.variationValues![1].isComplimentary, isFalse, reason: '$where: Lotus');
  }

  test('Variation keeps both keys through toJson / fromJson', () {
    final v = Variation.fromJson(group());
    expectMarked(v, 'parse');
    final out = v.toJson();
    expect(out['free_limit'], 3);
    expect((out['values'] as List)[0]['is_complimentary'], true);
    expect((out['values'] as List)[1].containsKey('is_complimentary'), isFalse);
    expectMarked(Variation.fromJson(out), 'round trip');
  });

  test('only true, 1, "1", "true", "on" mean complimentary; junk free_limit is 0', () {
    for (final yes in [true, 1, '1', 'true', 'on']) {
      expect(VariationValue.fromJson({'label': 'A', 'optionPrice': 1, 'is_complimentary': yes}).isComplimentary, isTrue, reason: '$yes');
    }
    for (final no in [false, 0, '0', '', null, 'off', 'no']) {
      expect(VariationValue.fromJson({'label': 'A', 'optionPrice': 1, 'is_complimentary': no}).isComplimentary, isFalse, reason: '$no');
    }
    for (final junk in [null, '', 0, -2, 'abc']) {
      expect(Variation.fromJson({...group(marked: false), 'free_limit': junk}).freeLimit, 0, reason: '$junk');
    }
  });

  test('a group that does not use the feature serialises without either key', () {
    final out = Variation.fromJson(group(marked: false)).toJson();
    expect(out.containsKey('free_limit'), isFalse);
    expect(jsonEncode(out).contains('is_complimentary'), isFalse);
  });

  test('both keys survive the menu disk cache (product and branch copy)', () {
    final fresh = Product.fromJson(apiProduct());
    final model = ProductModel.fromJson({
      'total_size': 1, 'limit': 10, 'offset': 1,
      'products': [jsonDecode(jsonEncode(fresh.toJson()))],
    });
    final stored = jsonEncode(model.toJson());
    final restored = ProductModel.fromJson(jsonDecode(stored) as Map<String, dynamic>).products!.single;
    expectMarked(restored.variations!.first, 'disk cache product');
    expectMarked(restored.branchProduct!.variations!.first, 'disk cache branch copy');
  });

  test('both keys survive the saved cart', () {
    final cart = CartModel.fromJson({
      'price': 24.95,
      'discounted_price': 24.95,
      'variations': [],
      'discount_amount': 0,
      'quantity': 1,
      'tax_amount': 0,
      'add_on_ids': [],
      'add_ons': [],
      'product': apiProduct(),
    });
    final restored = CartModel.fromJson(jsonDecode(jsonEncode(cart.toJson())) as Map<String, dynamic>);
    expectMarked(restored.product!.variations!.first, 'saved cart');
  });
}
