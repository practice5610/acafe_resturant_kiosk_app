import 'package:acafe_customer/common/models/product_model.dart';
import 'package:acafe_customer/common/widgets/custom_image_widget.dart';
import 'package:acafe_customer/features/kiosk/screens/kiosk_product_customize_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/kiosk_choices_harness.dart';

/// Admin "Allow quantity": which add-ons get a stepper.
void main() {
  const Size canvas = Size(2572, 4530);

  setUpAll(loadChoicesFonts);
  tearDown(() => CustomImageWidget.showProductImages = true);

  AddOns addOn(int id, String name,
          {bool? allow, bool isDefault = false, double price = 1}) =>
      AddOns(
          id: id,
          name: name,
          price: price,
          tax: 0,
          allowQuantity: allow,
          isDefault: isDefault);

  Product productWith(List<AddOns> addOns, {String type = 'multi'}) => Product(
        id: 1,
        name: 'Poffertjes',
        description: '',
        image: '',
        price: 6,
        tax: 0,
        discount: 0,
        discountType: 'amount',
        taxType: 'amount',
        addOns: addOns,
        addOnGroups: [
          AddOnGroup(
              id: 1, name: 'Toppings', selectionType: type, addons: addOns),
        ],
        variations: [],
      );

  Finder tile(String name) => find.ancestor(
      of: find.text(name),
      matching: find.byWidgetPredicate(
          (w) => w.runtimeType.toString() == '_SheetOptionTile'));

  Future<ChoicesDeps> open(WidgetTester tester, Product product) async {
    await setWindow(tester, canvas);
    final d = await choicesDeps(product: product, showImages: false);
    await tester
        .pumpWidget(d.app(KioskProductCustomizeStepScreen(product: product)));
    await settleChoices(tester);
    return d;
  }

  Future<void> tapName(WidgetTester tester, String name) async {
    await tester.tapAt(tester.getCenter(tile(name)));
    await settleChoices(tester);
  }

  /// The + zone is the tile's right edge.
  Future<void> tapRightEdge(WidgetTester tester, String name) async {
    final Rect r = tester.getRect(tile(name));
    await tester.tapAt(Offset(r.right - 60, r.center.dy));
    await settleChoices(tester);
  }

  Finder badge(String name, int quantity) =>
      find.descendant(of: tile(name), matching: find.text('$quantity'));

  group('the rule', () {
    final multi = AddOnGroup(selectionType: 'multi');
    final single = AddOnGroup(selectionType: 'single');

    test('without the flag the selection type decides, as before', () {
      expect(multi.showsStepper(addOn(1, 'a')), isTrue);
      expect(single.showsStepper(addOn(1, 'a')), isFalse);
    });

    test('the flag wins, and a default never gets a stepper', () {
      expect(multi.showsStepper(addOn(1, 'a', allow: false)), isFalse);
      expect(single.showsStepper(addOn(1, 'a', allow: true)), isTrue);
      expect(multi.showsStepper(addOn(1, 'a', allow: true, isDefault: true)),
          isFalse);
    });

    test('the flag is read from the API and survives the menu cache', () {
      for (final raw in [false, 0, '0']) {
        expect(AddOns.fromJson({'id': 1, 'allow_quantity': raw}).allowQuantity,
            isFalse);
      }
      expect(AddOns.fromJson({'id': 1}).allowQuantity, isNull);
      expect(AddOns.fromJson({'id': 1, 'allow_quantity': null}).allowQuantity,
          isNull);
      expect(
          AddOns.fromJson(addOn(1, 'a', allow: false).toJson()).allowQuantity,
          isFalse);
    });
  });

  testWidgets('quantity on: stepper and badge. Off: tap, tap again',
      (tester) async {
    final d = await open(
        tester,
        productWith([
          addOn(1, 'Strawberries', allow: true),
          addOn(2, 'Nutella', allow: false),
        ]));

    await tapName(tester, 'Strawberries');
    expect(badge('Strawberries', 1), findsOneWidget);
    await tapRightEdge(tester, 'Strawberries');
    expect(badge('Strawberries', 2), findsOneWidget);
    // A second tap on the tile itself removes it, whatever the quantity.
    await tapName(tester, 'Strawberries');
    expect(d.picks.addOnActiveList[0], isFalse);
    expect(d.picks.addOnQtyList[0], 1);

    await tapName(tester, 'Nutella');
    expect(d.picks.addOnActiveList[1], isTrue);
    expect(badge('Nutella', 1), findsNothing);
    await tapRightEdge(tester, 'Nutella');
    expect(d.picks.addOnActiveList[1], isFalse);
    expect(d.picks.addOnQtyList[1], 1);
    await drainChoices(tester);
  });

  testWidgets('single choice with quantity on: switching resets the count',
      (tester) async {
    final d = await open(
        tester,
        productWith([
          addOn(1, 'Vanilla', allow: true),
          addOn(2, 'Caramel', allow: false),
        ], type: 'single'));

    await tapName(tester, 'Vanilla');
    await tapRightEdge(tester, 'Vanilla');
    expect(badge('Vanilla', 2), findsOneWidget);
    await tapName(tester, 'Caramel');
    expect(d.picks.addOnActiveList, [false, true]);
    expect(d.picks.addOnQtyList, [1, 1]);
    expect(badge('Caramel', 1), findsNothing);
    await drainChoices(tester);
  });

  testWidgets('render the toppings page for the Figma comparison',
      (tester) async {
    const names = [
      'Nutella', 'Strawberries', 'White chocolate', 'Vanilla ice cream',
      'Banana', 'Pistachio', 'Belgian dark chocolate', 'Raspberries',
      'Blueberries', 'Caramel', 'Whipped cream', 'Dutch syrup (stroop)',
      'Honey', 'Cinnamon', 'Lotus',
    ];
    await open(
        tester,
        productWith([
          for (int i = 0; i < names.length; i++)
            addOn(i + 1, names[i], allow: i != 0),
        ]));
    await tapName(tester, 'Strawberries');
    await tapRightEdge(tester, 'Strawberries');
    await tapName(tester, 'Whipped cream');
    await tapName(tester, 'Nutella'); // quantity off: plain selected card
    const out = String.fromEnvironment('SHOT');
    if (out.isNotEmpty) {
      await tester.runAsync(() => Future<void>.delayed(
          const Duration(milliseconds: 500)));
      await settleChoices(tester);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile(out));
    }
    await drainChoices(tester);
  });
}
