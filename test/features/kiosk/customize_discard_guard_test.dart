import 'package:acafe_customer/common/models/product_model.dart';
import 'package:acafe_customer/common/widgets/custom_image_widget.dart';
import 'package:acafe_customer/features/kiosk/screens/kiosk_product_customize_sheet.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_discard_guard.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_remove_item_dialog.dart';
import 'package:acafe_customer/utill/images.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/kiosk_choices_harness.dart';

/// Removing one add-on never asks. Closing the sheet with changes asks once.
void main() {
  const Size canvas = Size(2572, 4530);
  const String title = 'DISCARD CHOICES?';

  setUpAll(loadChoicesFonts);
  tearDown(() => CustomImageWidget.showProductImages = true);

  final List<AddOns> addOns = [
    AddOns(id: 1, name: 'Banana', price: 2, tax: 0, allowQuantity: true),
    AddOns(id: 2, name: 'Honey', price: 1, tax: 0, allowQuantity: false),
  ];
  final Product product = Product(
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
          id: 1, name: 'Toppings', selectionType: 'multi', addons: addOns)
    ],
    variations: [],
  );

  Finder tile(String name) => find.ancestor(
      of: find.text(name),
      matching: find.byWidgetPredicate(
          (w) => w.runtimeType.toString() == '_SheetOptionTile'));

  bool closeRequested = false;

  Future<ChoicesDeps> open(WidgetTester tester) async {
    closeRequested = false;
    await setWindow(tester, canvas);
    final d = await choicesDeps(product: product, showImages: false);
    await tester.pumpWidget(d.app(KioskDiscardGuard(
      confirm: (context) async {
        closeRequested = true;
        return showKioskDiscardChoicesDialog(context,
            productName: 'Poffertjes');
      },
      child: KioskProductCustomizeStepScreen(product: product),
    )));
    await settleChoices(tester);
    return d;
  }

  Future<void> tapName(WidgetTester tester, String name) async {
    await tester.tapAt(tester.getCenter(tile(name)));
    await settleChoices(tester);
  }

  Future<void> back(WidgetTester tester) async {
    await tester.state<NavigatorState>(find.byType(Navigator).first).maybePop();
    await settleChoices(tester);
  }

  testWidgets('removing from the card, the chip and minus never asks',
      (tester) async {
    final d = await open(tester);

    await tapName(tester, 'Honey');
    await tapName(tester, 'Honey');
    expect(d.picks.addOnActiveList, [false, false]);

    await tapName(tester, 'Banana');
    final Rect r = tester.getRect(tile('Banana'));
    await tester.tapAt(Offset(r.left + 60, r.center.dy)); // minus
    await settleChoices(tester);
    expect(d.picks.addOnActiveList, [false, false]);

    await tapName(tester, 'Honey');
    final Finder chipX = find.byWidgetPredicate((w) =>
        w is SvgPicture &&
        '${w.bytesLoader}'.contains(Images.kioskSheetChipX));
    await tester.tapAt(tester.getCenter(chipX.first));
    await settleChoices(tester);
    expect(d.picks.addOnActiveList, [false, false]);

    expect(find.text(title), findsNothing);
    expect(closeRequested, isFalse);
    await drainChoices(tester);
  });

  testWidgets('closing with a choice asks, and keep editing keeps it',
      (tester) async {
    final d = await open(tester);
    await tapName(tester, 'Honey');

    await back(tester);
    expect(find.text(title), findsOneWidget);
    await tester.tap(find.text('KEEP EDITING'));
    await settleChoices(tester);
    expect(find.text(title), findsNothing);
    expect(d.picks.addOnActiveList, [false, true]);
    await drainChoices(tester);
  });

  testWidgets('nothing chosen, or chosen then removed: no question',
      (tester) async {
    await open(tester);
    await tapName(tester, 'Honey');
    await tapName(tester, 'Honey');
    final state =
        tester.state<KioskDiscardGuardState>(find.byType(KioskDiscardGuard));
    expect(state.hasChanges, isFalse);
    await drainChoices(tester);
  });
}
