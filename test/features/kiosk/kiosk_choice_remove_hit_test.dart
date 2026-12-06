import 'package:acafe_customer/common/models/product_model.dart';
import 'package:acafe_customer/common/widgets/custom_image_widget.dart';
import 'package:acafe_customer/features/kiosk/screens/kiosk_product_customize_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/kiosk_choices_harness.dart';

/// Every part of a choice tile's × removes that choice. It overhangs the
/// thumbnail, and taps there used to fall through and jump to another step.
void main() {
  setUpAll(loadChoicesFonts);
  tearDown(() => CustomImageWidget.showProductImages = true);

  testWidgets('every corner of the × removes and stays on the page',
      (tester) async {
    final addOns = [AddOns(id: 1, name: 'Mango', price: 1, tax: 0)];
    final other = [AddOns(id: 2, name: 'Oat', price: 1, tax: 0)];
    final product = Product(
      id: 1,
      name: 'Matcha',
      description: '',
      image: '',
      price: 6,
      tax: 0,
      discount: 0,
      discountType: 'amount',
      taxType: 'amount',
      addOns: [...addOns, ...other],
      addOnGroups: [
        AddOnGroup(id: 1, name: 'Fruit', selectionType: 'multi', addons: addOns),
        AddOnGroup(id: 2, name: 'Milk', selectionType: 'multi', addons: other),
      ],
      variations: [],
    );
    await setWindow(tester, const Size(2572, 4530));
    final d = await choicesDeps(product: product, showImages: false);
    await tester
        .pumpWidget(d.app(KioskProductCustomizeStepScreen(product: product)));
    await settleChoices(tester);

    // Move to the second page, then remove the first page's pick from there.
    d.picks.addAddOn(true, 0);
    await settleChoices(tester);
    await tester.tap(find.textContaining('NEXT'));
    await settleChoices(tester);
    expect(find.text('Oat'), findsOneWidget);

    final remove = find.byKey(const ValueKey('sheet-choice-remove'));
    for (final at in [
      const Alignment(0, -.7),
      const Alignment(.55, -.5),
      const Alignment(-.55, .5),
      Alignment.center,
    ]) {
      d.picks.addAddOn(true, 0);
      await settleChoices(tester);
      await tester.tapAt(at.withinRect(tester.getRect(remove)));
      await settleChoices(tester);
      expect(d.picks.addOnActiveList[0], isFalse, reason: '$at');
      expect(find.text('Oat'), findsOneWidget, reason: '$at');
    }
    await drainChoices(tester);
  });
}
