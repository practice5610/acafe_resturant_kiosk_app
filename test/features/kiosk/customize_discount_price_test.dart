import 'package:acafe_customer/common/models/product_model.dart';
import 'package:acafe_customer/features/kiosk/screens/kiosk_product_customize_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/kiosk_choices_harness.dart';

/// The price under the product name is the one the menu card and the cart
/// show: the product's discount is already taken off.
void main() {
  setUpAll(loadChoicesFonts);

  Product drink(double? discount, String? type) => Product(
        id: 1,
        name: 'Latte',
        description: '',
        image: '',
        price: 6,
        tax: 0,
        taxType: 'amount',
        discount: discount,
        discountType: type,
        addOns: const [],
        addOnGroups: const [],
        variations: [
          Variation(
              name: 'Milk',
              min: 0,
              max: 0,
              isRequired: false,
              isMultiSelect: false,
              variationValues: [
                VariationValue(level: 'Oat', optionPrice: 0.7),
                VariationValue(level: 'Soy', optionPrice: 0.7),
              ]),
        ],
      );

  const Map<String, Size> windows = {
    'portrait': Size(1080, 1920),
    'landscape': Size(1366, 1024),
  };
  const List<(double, String, String)> cases = [
    (25, 'percent', '€4.50'),
    (1.5, 'amount', '€4.50'),
    (0, 'percent', '€6.00'),
  ];

  windows.forEach((name, window) {
    for (final (discount, type, shown) in cases) {
      testWidgets('$name: $discount $type off €6.00 shows $shown',
          (tester) async {
        await setWindow(tester, window);
        final d = await choicesDeps(product: drink(discount, type));
        await tester.pumpWidget(d.app(window.width > window.height
            ? KioskProductCustomizeLandscapeScreen(product: d.product)
            : KioskProductCustomizeStepScreen(product: d.product)));
        await settleChoices(tester);

        expect(find.text(shown), findsOneWidget);
        if (shown != '€6.00') expect(find.textContaining('€6.00'), findsNothing);
        // The button charges the same amount.
        expect(find.textContaining(' $shown'), findsOneWidget);
        await drainChoices(tester);
      });
    }
  });
}
