import 'dart:convert';

import 'package:acafe_customer/common/models/product_model.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_allergen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const milk = {'id': 1, 'tag': 'Milk', 'is_allergen': true};

  Map<String, dynamic> group(List<dynamic>? allergens) => {
        'name': 'Milk',
        'type': 'single',
        'required': 'off',
        'values': [
          {
            'label': 'Oat',
            'optionPrice': 0,
            if (allergens != null) 'allergens': allergens,
          }
        ],
      };

  test('option and add-on allergens parse and survive the menu cache', () {
    final product = Product.fromJson({
      'id': 1,
      'variations': [group([milk])],
      // The API leaves the branch structure bare.
      'branch_product': {
        'is_available': 1,
        'variations': [group(null)],
      },
      'add_ons': [
        {'id': 2, 'name': 'Cream', 'allergens': [milk]}
      ],
    });
    final cached =
        Product.fromJson(jsonDecode(jsonEncode(product.toJson())));

    for (final p in [product, cached]) {
      for (final variations in [p.variations!, p.branchProduct!.variations!]) {
        expect(
            kioskTagAllergens(variations.single.variationValues!.single.allergens),
            {KioskAllergen.milk});
      }
      expect(kioskTagAllergens(p.addOns!.single.allergens),
          {KioskAllergen.milk});
    }
  });
}
