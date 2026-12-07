import 'package:acafe_customer/common/models/product_model.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_popup.dart';
import 'package:acafe_customer/features/kiosk/screens/kiosk_product_customize_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/kiosk_choices_harness.dart';

/// Landscape product steps against Figma section 2780:1162. The scale is 1 at
/// 1366x1024, so positions below are the frames' own (sheet y + 80).
void main() {
  const Size canvas = Size(1366, 1024);
  const Key sheet = ValueKey('landscape-customize-sheet');
  const Key primary = ValueKey('landscape-customize-primary');
  const Key previous = ValueKey('landscape-customize-previous');
  const Key close = ValueKey('landscape-customize-close');
  const String milk = 'Would you like it with alternative milk?';
  const String extras = 'Would you like to add something?';
  const String vessel = 'Would you like it in CUP or in CAN?';

  setUpAll(loadChoicesFonts);

  Product drink({bool photos = false, String name = 'Iced Strawberry Latte'}) {
    VariationValue v(String level, double price) =>
        VariationValue(level: level, optionPrice: price);
    final List<AddOns> addOns = [
      for (int i = 0; i < 14; i++)
        AddOns(
            id: i + 1,
            name: 'Extra ${i + 1}',
            price: 0.9,
            tax: 0,
            image: photos ? 'extra$i.webp' : null),
    ];
    return Product(
      id: 1,
      name: name,
      description: '<p>Creamy milk and smooth matcha over strawberry.</p>',
      image: '',
      price: 6,
      tax: 0,
      discount: 0,
      discountType: 'amount',
      taxType: 'amount',
      addOns: addOns,
      addOnGroups: [
        AddOnGroup(id: 1, name: 'Extras', headingText: extras, addons: addOns),
      ],
      variations: [
        Variation(
            name: 'Milk',
            headingText: milk,
            min: 0,
            max: 0,
            isRequired: false,
            isMultiSelect: false,
            variationValues: [
              for (final n in ['Oat', 'Coconut', 'Almond', 'Soy', 'Banana'])
                v('$n milk', 0.7)
            ]),
        Variation(
            name: 'Cup or can',
            headingText: vessel,
            min: 0,
            max: 0,
            isRequired: true,
            isMultiSelect: false,
            variationValues: [v('Cup', 0), v('Can', 0)]),
      ],
    );
  }

  Future<ChoicesDeps> open(WidgetTester tester,
      {Product? product, Size size = canvas}) async {
    await setWindow(tester, size);
    final d = await choicesDeps(product: product ?? drink());
    await tester.pumpWidget(
        d.app(KioskProductCustomizeLandscapeScreen(product: d.product)));
    await settleChoices(tester);
    return d;
  }

  Finder typed(String type) =>
      find.byWidgetPredicate((w) => w.runtimeType.toString() == type);
  Rect tile(WidgetTester tester, String label) => tester.getRect(
      find.ancestor(of: find.text(label), matching: typed('_SheetOptionTile')));
  void near(Rect actual, double x, double y, double w, double h) {
    expect(actual.left, moreOrLessEquals(x, epsilon: 0.6));
    expect(actual.top, moreOrLessEquals(y, epsilon: 0.6));
    expect(actual.width, moreOrLessEquals(w, epsilon: 0.6));
    expect(actual.height, moreOrLessEquals(h, epsilon: 0.6));
  }

  Future<void> tapKey(WidgetTester tester, Key key) async {
    await tester.tap(find.byKey(key));
    await settleChoices(tester);
  }

  testWidgets('03: sheet, chrome and a 3-column text grid', (tester) async {
    await open(tester);
    near(tester.getRect(find.byKey(sheet)), 0, 80, 1366, 944);
    near(tester.getRect(find.byKey(close)), 40, 108, 52.8, 52.8);
    near(tester.getRect(find.byKey(previous)), 40, 928, 637, 76);
    near(tester.getRect(find.byKey(primary)), 689, 928, 637, 76);
    near(tile(tester, 'Oat milk'), 480, 256, 275.064, 117.579);
    near(tile(tester, 'Almond milk'), 1050.08, 256, 275.064, 117.579);
    near(tile(tester, 'Soy milk'), 480, 383.56, 275.064, 117.579);
    expect(find.text(milk), findsOneWidget);
    // Drawn at full size: 558 wide in Figma, not shrunk to fit its row.
    expect(tester.getRect(find.text(milk)).width,
        moreOrLessEquals(558, epsilon: 8));
    expect(find.text('OPTIONAL'), findsOneWidget);
    expect(find.text('Choose up to 1'), findsOneWidget);
    expect(find.text('NEXT €6.00'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    await drainChoices(tester);
  });

  testWidgets('04a: a group with photos uses 4 columns', (tester) async {
    await open(tester, product: drink(photos: true));
    await tapKey(tester, primary);
    near(tile(tester, 'Extra 1'), 480, 256, 203.804, 149.646);
    near(tile(tester, 'Extra 4'), 1121.34, 256, 203.804, 149.646);
    await drainChoices(tester);
  });

  testWidgets('05: cup and can side by side, ADD wakes up after a choice',
      (tester) async {
    final d = await open(tester);
    await tapKey(tester, primary);
    await tapKey(tester, primary);
    Rect card(int i) => tester.getRect(typed('_LandscapeVesselCard').at(i));
    near(card(0), 480, 256, 417.584, 306.418);
    near(card(1), 907.56, 256, 417.584, 306.418);
    expect(find.text('REQUIRED'), findsOneWidget);
    expect(find.text('ADD TO ORDER €6.00'), findsOneWidget);
    await tapKey(tester, primary);
    expect(find.text(vessel), findsOneWidget); // still blocked
    await tester.tap(find.text('Cup'));
    await settleChoices(tester);
    expect(d.picks.selectedVariations[1], [true, false]);
    await drainChoices(tester);
  });

  testWidgets('steps slide right to left, and back the other way',
      (tester) async {
    final d = await open(tester);
    await tester.tap(find.text('Oat milk'));
    await settleChoices(tester);
    double x(String text) => tester.getTopLeft(find.text(text)).dx;
    final double rest = x(milk);
    final Offset button = tester.getTopLeft(find.byKey(primary));

    await tester.tap(find.byKey(primary));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(x(milk), lessThan(rest));
    expect(x(extras), greaterThan(rest));
    expect(tester.getTopLeft(find.byKey(primary)), button);
    expect(tester.getTopLeft(find.byKey(close)), const Offset(40, 108));
    await settleChoices(tester);
    expect(find.text(milk), findsNothing);
    expect(x(extras), moreOrLessEquals(rest, epsilon: 0.1));

    await tester.tap(find.byKey(previous));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(x(milk), lessThan(rest));
    expect(x(extras), greaterThan(rest));
    await settleChoices(tester);
    expect(find.text(extras), findsNothing);
    expect(d.picks.selectedVariations[0].first, isTrue);
    await drainChoices(tester);
  });

  testWidgets('a double tap on NEXT moves one step', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(primary));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(find.byKey(primary));
    await settleChoices(tester);
    expect(find.text(extras), findsOneWidget);
    expect(find.text(vessel), findsNothing);
    await drainChoices(tester);
  });

  testWidgets('04b/04c: seven squares, +N MORE, and CHOOSE goes to the step',
      (tester) async {
    final d = await open(tester);
    d.picks.setCartVariationIndex(0, 0, d.product, false);
    for (int i = 0; i < 9; i++) {
      d.picks.addAddOn(true, i);
    }
    d.picks.setAddOnQuantity(true, 0);
    await settleChoices(tester);
    await tester
        .tap(find.byKey(const ValueKey('landscape-choice-remove')).first);
    await settleChoices(tester);
    expect(d.picks.selectedVariations[0], everyElement(isFalse));
    expect(find.text(milk), findsOneWidget); // × does not change the step
    d.picks.setCartVariationIndex(0, 0, d.product, false);
    await settleChoices(tester);
    // 10 picks + the empty cup/can square = 11: seven shown, four behind.
    expect(typed('_LandscapeChoiceSquare'), findsNWidgets(8));
    // A short name stays centred under its own square.
    expect(tester.getCenter(find.text('OAT MILK')).dx,
        moreOrLessEquals(89.3, epsilon: 0.6));
    await tester.tap(find.text('+4'));
    await settleChoices(tester);
    const Key popup = ValueKey('landscape-choices');
    near(tester.getRect(find.byKey(popup)), 363, 119.5, 640, 785);
    expect(find.text('Add-ons (9):'), findsOneWidget);

    // One portion: the bin removes it.
    await tester.tap(find.byKey(const ValueKey('landscape-choices-trash-1')));
    await settleChoices(tester);
    expect(d.picks.addOnActiveList[1], isFalse);
    expect(find.text('Add-ons (8):'), findsOneWidget);

    await tester.ensureVisible(find.text('CHOOSE'));
    await settleChoices(tester);
    await tester.tap(find.text('CHOOSE'));
    await settleChoices(tester);
    expect(find.byKey(popup), findsNothing);
    expect(find.text(vessel), findsOneWidget);
    await drainChoices(tester);
  });

  testWidgets('04d: opens over the menu and asks before losing choices',
      (tester) async {
    await setWindow(tester, canvas);
    final d = await choicesDeps(product: drink());
    await tester.pumpWidget(d.app(Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () => openKioskCustomize(context, d.product),
            child: const Text('MENU'),
          ),
        ),
      ),
    )));
    Future<void> start() async {
      await tester.tap(find.text('MENU'));
      await settleChoices(tester);
    }

    await start();
    expect(find.text('MENU'), findsOneWidget); // still painted behind
    // Nothing chosen: closes at once, also with PREVIOUS on step 1.
    await tapKey(tester, previous);
    expect(find.byKey(sheet), findsNothing);

    await start();
    await tester.tap(find.text('Oat milk'));
    await settleChoices(tester);
    await tester.tapAt(const Offset(683, 40)); // the scrim
    await settleChoices(tester);
    expect(find.text('Remove this item?'), findsOneWidget);
    expect(find.text('Your choices for Iced Strawberry Latte will be lost.'),
        findsOneWidget);
    expect(find.byKey(LandscapePopupCard.closeKey), findsNothing);
    near(tester.getRect(find.byType(LandscapePopupCard)), 363, 389, 640, 246);
    expect(tester.getCenter(find.text('REMOVE')).dx,
        lessThan(tester.getCenter(find.text('KEEP ITEM')).dx));
    await tester.tap(find.text('KEEP ITEM'));
    await settleChoices(tester);
    expect(d.picks.selectedVariations[0].first, isTrue);

    await tapKey(tester, close);
    await tester.tap(find.text('REMOVE'));
    await settleChoices(tester);
    expect(find.byKey(sheet), findsNothing);
    await drainChoices(tester);
  });

  for (final Size size in const [
    Size(1280, 800),
    Size(1194, 834),
    Size(1024, 768),
    Size(1920, 1080),
    Size(1000, 1000),
  ]) {
    testWidgets('fits ${size.width.toInt()}x${size.height.toInt()}',
        (tester) async {
      await open(tester,
          size: size,
          product: drink(
              name: 'A very long seasonal strawberry and matcha latte name'));
      for (int i = 0; i < 2; i++) {
        expect(tester.takeException(), isNull);
        await tapKey(tester, primary);
      }
      expect(tester.takeException(), isNull);
      final Rect a = tester.getRect(typed('_LandscapeVesselCard').at(0));
      final Rect b = tester.getRect(typed('_LandscapeVesselCard').at(1));
      expect(a.top, b.top);
      expect(b.right, lessThanOrEqualTo(size.width));
      await drainChoices(tester);
    });
  }
}
