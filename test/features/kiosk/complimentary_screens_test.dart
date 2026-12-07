import 'package:acafe_customer/common/models/config_model.dart';
import 'package:acafe_customer/common/models/product_model.dart';
import 'package:acafe_customer/features/branch/providers/branch_provider.dart';
import 'package:acafe_customer/features/cart/providers/cart_provider.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_cart_totals.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_place_order.dart';
import 'package:acafe_customer/features/kiosk/screens/kiosk_product_customize_sheet.dart';
import 'package:acafe_customer/features/pos/domain/pos_responsive.dart';
import 'package:acafe_customer/features/pos/screens/pos_product_customize_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../helpers/complimentary_product.dart';
import '../../helpers/kiosk_choices_harness.dart';

/// "Free" on every customise surface, driven through the real screens.
/// All four toppings (2.90 charged) + Caramel x3 + Syrup (2.60 charged).
void main() {
  setUpAll(loadChoicesFonts);

  Future<ChoicesDeps> picked({bool free = true}) async {
    final d = await choicesDeps(product: complimentaryProduct(free: free));
    for (int i = 0; i < 4; i++) {
      d.picks.setCartVariationIndex(0, i, d.product, true);
    }
    d.picks.addAddOn(true, 0);
    d.picks.addAddOn(true, 1);
    d.picks.setAddOnQuantity(true, 0);
    d.picks.setAddOnQuantity(true, 0);
    return d;
  }

  final Map<String, (Size, Widget Function(Product))> screens = {
    'portrait sheet': (const Size(2572, 4530), (p) => KioskProductCustomizeStepScreen(product: p)),
    'portrait one page': (const Size(1080, 1920), (p) => KioskProductCustomizeScreen(product: p)),
    'landscape sheet': (const Size(1366, 1024), (p) => KioskProductCustomizeLandscapeScreen(product: p)),
    'POS': (
      const Size(1280, 1024),
      (p) => PosMetricsScope(
          metrics: PosMetrics.resolve(const Size(1280, 1024)),
          child: PosProductCustomizeScreen(product: p))
    ),
  };

  screens.forEach((name, screen) {
    testWidgets('$name: heading says 2 free, the two covered toppings say Free',
        (tester) async {
      await setWindow(tester, screen.$1);
      final d = await picked();
      await tester.pumpWidget(d.app(screen.$2(d.product)));
      await settleChoices(tester);
      expect(find.textContaining('2 free'), findsWidgets);
      expect(find.text('Free'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
      await drainChoices(tester);
    });

    testWidgets('$name: a product without Free shows neither', (tester) async {
      await setWindow(tester, screen.$1);
      final d = await picked(free: false);
      await tester.pumpWidget(d.app(screen.$2(d.product)));
      await settleChoices(tester);
      expect(find.textContaining('2 free'), findsNothing);
      expect(find.text('Free'), findsNothing);
      await drainChoices(tester);
    });
  });

  testWidgets('the cart line is built at the charged price', (tester) async {
    final d = await picked();
    late BuildContext context;
    await tester.pumpWidget(d.app(Builder(builder: (c) {
      context = c;
      return const SizedBox();
    })));
    final line = buildKioskCartModel(context, d.product);
    expect(line.price, closeTo(12.90, 1e-9));
    expect(kioskLineTotal(line), closeTo(15.50, 1e-9));
    d.picks.setCartVariationIndex(0, 0, d.product, true); // Nutella off: Honey moves up
    expect(buildKioskCartModel(context, d.product).price, closeTo(12.00, 1e-9));
  });

  testWidgets('one covered sauce says Free on the POS card', (tester) async {
    await setWindow(tester, const Size(1280, 1024));
    final d = await choicesDeps(product: complimentaryProduct());
    d.picks.addAddOn(true, 1);
    await tester.pumpWidget(d.app(screens['POS']!.$2(d.product)));
    await settleChoices(tester);
    expect(find.text('Free'), findsOneWidget);
    d.picks.setAddOnQuantity(true, 1);
    d.picks.setAddOnQuantity(true, 1); // 3 portions, 2 free: normal price again
    await settleChoices(tester);
    expect(find.text('Free'), findsNothing);
    await drainChoices(tester);
  });

  testWidgets('Your choices: covered rows say Free, a partly free sauce its charge',
      (tester) async {
    await setWindow(tester, const Size(2572, 4530));
    // Enough picks for the "+N" tile that opens the popup.
    final base = complimentaryProduct();
    for (int id = 5; id < 12; id++) {
      final extra = AddOns(id: id, name: 'Extra $id', price: 0.30, tax: 0);
      base.addOns!.add(extra);
    }
    final d = await choicesDeps(product: base);
    d.picks.setCartVariationIndex(0, 0, d.product, true);
    for (int i = 0; i < d.product.addOns!.length; i++) {
      if (i != 3) d.picks.addAddOn(true, i);
    }
    d.picks.setAddOnQuantity(true, 0);
    d.picks.setAddOnQuantity(true, 0); // Caramel x3: 2 free
    await tester.pumpWidget(d.app(KioskProductCustomizeStepScreen(product: d.product)));
    await settleChoices(tester);
    await tester.tap(find.textContaining(RegExp(r'^\+\d+$')));
    await settleChoices(tester);
    Finder inRow(String key, String text) =>
        find.descendant(of: find.byKey(ValueKey(key)), matching: find.text(text));
    expect(inRow('choice-variation-0-0', 'Free'), findsOneWidget);
    expect(inRow('choice-addon-0', '+ €1.10'), findsOneWidget);
    expect(inRow('choice-addon-1', '+ €1.50'), findsOneWidget);
    await drainChoices(tester);
  });

  testWidgets('landscape: the button total and the choices pop-up leave free picks out',
      (tester) async {
    await setWindow(tester, const Size(1366, 1024));
    // Enough picks for the "+N MORE" square that opens the pop-up.
    final base = complimentaryProduct();
    for (int id = 5; id < 12; id++) {
      base.addOns!.add(AddOns(id: id, name: 'Extra $id', price: 0.30, tax: 0));
    }
    final d = await choicesDeps(product: base);
    d.picks.setCartVariationIndex(0, 0, d.product, true);
    d.picks.setCartVariationIndex(0, 1, d.product, true);
    await tester.pumpWidget(
        d.app(KioskProductCustomizeLandscapeScreen(product: d.product)));
    await settleChoices(tester);
    final button = find.byKey(const ValueKey('landscape-customize-primary'));
    expect(find.descendant(of: button, matching: find.textContaining('10.00')),
        findsOneWidget, reason: 'two free toppings add nothing');

    for (int i = 0; i < d.product.addOns!.length; i++) {
      if (i != 3) d.picks.addAddOn(true, i);
    }
    await settleChoices(tester);
    await tester.tap(find.textContaining(RegExp(r'^\+\d+')).first);
    await settleChoices(tester);
    final popup = find.byKey(const ValueKey('landscape-choices'));
    expect(popup, findsOneWidget);
    // Nutella, Lotus, Caramel and Syrup; Cream is never free.
    expect(find.descendant(of: popup, matching: find.text('Free')), findsNWidgets(4));
    expect(find.descendant(of: popup, matching: find.text('+ €0.90')), findsOneWidget);
    await drainChoices(tester);
  });

  testWidgets('quote and order both tell the server this app supports Free',
      (tester) async {
    final d = await picked();
    late BuildContext context;
    await tester.pumpWidget(d.app(ChangeNotifierProvider<BranchProvider>(
      create: (_) => _NoBranch(),
      child: Builder(builder: (c) {
        context = c;
        return const SizedBox();
      }),
    )));
    context.read<CartProvider>().cartList.add(buildKioskCartModel(context, d.product));
    final body = kioskOrderBody(context, amount: 15.5).toJson();
    expect(body['supports_complimentary'], isTrue);
    final line = (body['cart'] as List).single as Map<String, dynamic>;
    expect(line['add_on_ids'], containsAllInOrder([1, 2]));
    expect(line['variations'][0]['values']['label'],
        ['Nutella', 'Lotus', 'Honey', 'Strawberry'], reason: 'menu order');
  });
}

class _NoBranch extends BranchProvider {
  _NoBranch() : super(splashRepo: null);
  @override
  Branches? getBranch({int? id}) => null;
}
