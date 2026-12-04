import 'package:acafe_customer/common/widgets/custom_image_widget.dart';
import 'package:acafe_customer/features/kiosk/screens/kiosk_product_customize_sheet.dart';
import 'package:acafe_customer/features/kiosk/theme/kiosk_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/kiosk_choices_harness.dart';

/// Portrait "Your choices" popup (Figma 2657:1611), driven through the real
/// portrait sheet at the design canvas, so 1 logical px = 1 Figma px.
void main() {
  const Size canvas = Size(2572, 4530);
  const String longName =
      'Vanilla cold foam with an unreasonably long back office name that '
      'cannot possibly fit on one line of the choice row at any size at all';

  setUpAll(loadChoicesFonts);
  tearDown(() => CustomImageWidget.showProductImages = true);

  Finder moreTile() => find.textContaining(RegExp(r'^\+\d+$'));
  Finder row(String key) => find.byKey(ValueKey(key));
  Finder addOn(int index) => row('choice-addon-$index');
  Finder inRow(Finder r, Finder f) => find.descendant(of: r, matching: f);
  Finder textIn(Finder r, String text) => inRow(r, find.text(text));

  Future<ChoicesDeps> open(WidgetTester tester,
      {ChoicesDeps? deps, bool select = true}) async {
    await setWindow(tester, canvas);
    final d = deps ?? await choicesDeps();
    if (select) d.selectEverything();
    await tester
        .pumpWidget(d.app(KioskProductCustomizeStepScreen(product: d.product)));
    await settleChoices(tester);
    await tester.tap(moreTile());
    await settleChoices(tester);
    return d;
  }

  Future<void> tapIn(WidgetTester tester, Finder r, String key) async {
    final Finder target = inRow(r, find.byKey(ValueKey(key)));
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await settleChoices(tester);
  }

  testWidgets('+N is computed and the popup has the Figma geometry',
      (tester) async {
    // 2 variations + 11 add-ons = 12 tiles (cup/can unpicked adds one).
    final d = await open(tester);
    final int selected = d.picks.addOnActiveList.where((a) => a).length;
    // milk + add-ons + the cup/can placeholder, minus the 7 shown inline.
    expect(find.text('+${selected + 2 - 7}'), findsOneWidget);

    final Rect done = tester.getRect(row('choices-done'));
    expect(done.size, const Size(1874, 252));
    expect(done.left, 247 + 102);
    expect(done.top, closeTo(1089 + 1998, 0.01));
    expect(tester.getSize(addOn(0)), const Size(1836, 182));
    expect(find.text('YOUR CHOICES'), findsOneWidget);
    expect(find.text('Milk:'), findsOneWidget);
    expect(
        find.text(
            'Extras (${d.product.addOnGroups!.first.addons.where((a) => d.picks.addOnActiveList[d.product.indexOfAddOn(a.id)!]).length}):'),
        findsOneWidget);
    expect(find.text('Cup or can:'), findsOneWidget);
    expect(find.text('Not chosen yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await drainChoices(tester);
  });

  testWidgets(
      'quantity 1 shows trash and +, quantity 2 the stepper; swaps back',
      (tester) async {
    final d = await open(tester);
    final Finder one = addOn(0);
    expect(inRow(one, row('choices-trash')), findsOneWidget);
    expect(inRow(one, row('choices-plus')), findsOneWidget);
    expect(inRow(one, row('choices-minus')), findsNothing);
    expect(textIn(one, '+ €0.90'), findsOneWidget);

    final Finder two = addOn(1);
    expect(inRow(two, row('choices-minus')), findsOneWidget);
    expect(inRow(two, row('choices-trash')), findsNothing);
    expect(textIn(two, '+ €1.80'), findsOneWidget);

    String footer() =>
        tester.widgetList<Text>(find.textContaining('NEXT €')).single.data!;
    final String before = footer();
    await tapIn(tester, two, 'choices-minus');
    expect(d.picks.addOnQtyList[1], 1);
    expect(inRow(two, row('choices-trash')), findsOneWidget);
    expect(inRow(two, row('choices-minus')), findsNothing);
    expect(textIn(two, '+ €0.90'), findsOneWidget);
    // The sheet behind is live.
    expect(footer(), isNot(before));

    await tapIn(tester, two, 'choices-plus');
    expect(d.picks.addOnQtyList[1], 2);
    expect(footer(), before);
    await drainChoices(tester);
  });

  testWidgets('default, optional single and required single add-ons',
      (tester) async {
    final d = await open(tester);
    expect(textIn(addOn(7), 'Included'), findsOneWidget);
    expect(inRow(addOn(7), find.byType(GestureDetector)), findsNothing);

    expect(inRow(addOn(8), row('choices-trash')), findsOneWidget);
    expect(inRow(addOn(8), row('choices-plus')), findsNothing);

    expect(textIn(addOn(10), 'CHANGE'), findsOneWidget);
    expect(inRow(addOn(10), row('choices-trash')), findsNothing);

    await tapIn(tester, addOn(8), 'choices-trash');
    expect(d.picks.addOnActiveList[8], isFalse);
    // Its section is gone with it, label included.
    expect(find.textContaining('Topping'), findsNothing);
    await drainChoices(tester);
  });

  testWidgets('removing the last add-on drops the sections, popup stays open',
      (tester) async {
    final product = buildChoicesProduct();
    // Only the multi group, without its default.
    product.addOns!.removeWhere((a) => a.id! >= 8);
    product.addOnGroups!.removeRange(1, 3);
    product.addOnGroups!.first.addons.removeWhere((a) => a.id! >= 8);
    final d = await choicesDeps(product: product);
    d.picks.setCartVariationIndex(0, 0, d.product, false);
    for (int i = 0; i < 7; i++) {
      d.picks.addAddOn(true, i);
    }
    await open(tester, deps: d, select: false);
    expect(find.text('Extras (7):'), findsOneWidget);

    for (int i = 0; i < 7; i++) {
      await tapIn(tester, addOn(i), 'choices-trash');
    }
    expect(d.picks.addOnActiveList.contains(true), isFalse);
    expect(find.textContaining('Extras ('), findsNothing);
    expect(find.text('YOUR CHOICES'), findsOneWidget);
    expect(find.text('Milk:'), findsOneWidget);
    expect(moreTile(), findsNothing);
    await drainChoices(tester);
  });

  testWidgets('a free milk is one line, a paid one shows its price',
      (tester) async {
    final d = await open(tester);
    final Finder free = row('choice-variation-0-0');
    expect(inRow(free, find.byType(Text)), findsNWidgets(2)); // name, CHANGE
    d.picks.setCartVariationIndex(0, 1, d.product, false);
    await settleChoices(tester);
    final Finder paid = row('choice-variation-0-1');
    expect(textIn(paid, '+ €0.70'), findsOneWidget);
    expect(tester.getSize(paid).height, 182);
    await drainChoices(tester);
  });

  testWidgets('CHANGE and CHOOSE open that group\'s own page', (tester) async {
    await open(tester);
    await tester.ensureVisible(find.text('CHOOSE'));
    await tester.pump();
    await tester.tap(find.text('CHOOSE'));
    await settleChoices(tester);
    expect(find.text('YOUR CHOICES'), findsNothing);
    expect(find.text('Cup or can'), findsOneWidget); // the page's question

    await tester.tap(moreTile());
    await settleChoices(tester);
    await tapInText(tester, addOn(10), 'CHANGE');
    expect(find.text('YOUR CHOICES'), findsNothing);
    expect(find.text('Base'), findsOneWidget); // third add-on group's page
    await drainChoices(tester);
  });

  testWidgets('back, DONE and the scrim close it with selections intact',
      (tester) async {
    final d = await open(tester);
    final String picks = '${d.picks.addOnActiveList}${d.picks.addOnQtyList}';
    for (final Future<void> Function() close in [
      () => tester.tap(row('choices-back')),
      () => tester.tap(row('choices-done')),
      () => tester.tapAt(const Offset(50, 50)),
    ]) {
      if (find.text('YOUR CHOICES').evaluate().isEmpty) {
        await tester.tap(moreTile());
        await settleChoices(tester);
      }
      // A tap inside the card does not dismiss.
      await tester.tapAt(const Offset(1286, 1110));
      await settleChoices(tester);
      expect(find.text('YOUR CHOICES'), findsOneWidget);
      await close();
      await settleChoices(tester);
      expect(find.text('YOUR CHOICES'), findsNothing);
      expect(find.byType(KioskProductCustomizeStepScreen), findsOneWidget);
    }
    expect('${d.picks.addOnActiveList}${d.picks.addOnQtyList}', picks);
    await drainChoices(tester);
  });

  testWidgets('pictures off drops the thumb column', (tester) async {
    CustomImageWidget.showProductImages = false;
    final d = await choicesDeps(showImages: false);
    await open(tester, deps: d);
    expect(row('choice-thumb'), findsNothing);
    final Rect r = tester.getRect(addOn(0));
    expect(r.size, const Size(1836, 182));
    // Texts start at the row's own padding: 3 border + 28.
    expect(tester.getRect(textIn(addOn(0), 'Whipped cream')).left, r.left + 31);
    await drainChoices(tester);
  });

  testWidgets('a long name ellipsizes on one line', (tester) async {
    final d =
        await choicesDeps(product: buildChoicesProduct(longName: longName));
    await open(tester, deps: d);
    final Finder name = textIn(addOn(4), longName);
    expect(tester.getSize(name).height, 48);
    expect(tester.widget<Text>(name).overflow, TextOverflow.ellipsis);
    expect(tester.getSize(addOn(4)).height, 182);
    expect(tester.takeException(), isNull);
    await drainChoices(tester);
  });

  testWidgets('scroll thumb follows viewport / content; fade only with more',
      (tester) async {
    final d = await open(tester);
    final Finder scrollable = find.descendant(
        of: find.byType(RawScrollbar), matching: find.byType(Scrollable));

    double thumbHeight() {
      double? height;
      expect(
        find.byType(RawScrollbar),
        paints
          ..something((method, args) {
            if (method != #drawRRect) return false;
            final RRect rect = args[0] as RRect;
            // The 16-wide bar at x 1858 painted in the thumb colour.
            if (rect.left != 1858 ||
                (args[1] as Paint).color.toARGB32() !=
                    KioskChoicesSpec.ink.toARGB32()) {
              return false;
            }
            height = rect.height;
            return true;
          }),
      );
      return height!;
    }

    ScrollPosition position() =>
        tester.state<ScrollableState>(scrollable).position;
    double expected() => 1643 * 1643 / (position().maxScrollExtent + 1643);

    expect(position().viewportDimension, 1643);
    final double full = thumbHeight();
    expect(full, closeTo(expected(), 1));
    expect(row('choices-fade'), findsOneWidget);

    position().jumpTo(position().maxScrollExtent);
    await settleChoices(tester);
    expect(row('choices-fade'), findsNothing);

    // Less content: a longer thumb.
    position().jumpTo(0);
    d.picks.addAddOn(false, 4);
    d.picks.addAddOn(false, 5);
    await settleChoices(tester);
    expect(thumbHeight(), greaterThan(full));
    expect(thumbHeight(), closeTo(expected(), 1));

    // Content that fits: no thumb, no fade, and the popup keeps its height.
    for (int i = 0; i < d.picks.addOnActiveList.length; i++) {
      d.picks.addAddOn(i == 0, i);
    }
    await settleChoices(tester);
    expect(position().maxScrollExtent, 0);
    expect(row('choices-fade'), findsNothing);
    expect(
      find.byType(RawScrollbar),
      isNot(paints
        ..something((method, args) =>
            method == #drawRRect && (args[0] as RRect).left == 1858)),
    );
    expect(tester.getRect(row('choices-done')).top, closeTo(1089 + 1998, 0.01));
    await drainChoices(tester);
  });
}

Future<void> tapInText(WidgetTester tester, Finder row, String text) async {
  final Finder target = find.descendant(of: row, matching: find.text(text));
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await settleChoices(tester);
}
