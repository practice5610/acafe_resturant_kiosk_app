import 'package:acafe_customer/common/models/cart_model.dart';
import 'package:acafe_customer/common/models/product_model.dart';
import 'package:acafe_customer/common/providers/product_provider.dart';
import 'package:acafe_customer/features/branch/providers/branch_provider.dart';
import 'package:acafe_customer/features/cart/providers/cart_provider.dart';
import 'package:acafe_customer/features/kiosk/landscape/screens/landscape_order_summary_screen.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_order_panel.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_order_line_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../helpers/kiosk_layout_harness.dart';

CartModel _line(String name) => CartModel(
      10,
      10,
      const [],
      0,
      1,
      0,
      const [],
      Product(id: name.hashCode, name: name, image: '', price: 10),
      const [],
    );

Finder _row(String name) => find
    .ancestor(of: find.text(name), matching: find.byType(SizeTransition))
    .first;

Future<CartProvider> _pump(
    WidgetTester tester, Widget screen, List<String> names) async {
  await pumpKioskScreen(tester, const Size(1366, 1024), screen,
      providers: [
        ...await kioskBaseProviders(withAuth: true),
        ChangeNotifierProvider<BranchProvider>(
            create: (_) => BranchProvider(splashRepo: null)),
        ChangeNotifierProvider<ProductProvider>(
            create: (_) => ProductProvider(productRepo: null)),
      ]);
  final cart = Provider.of<CartProvider>(
      tester.element(find.byWidget(screen)),
      listen: false);
  cart.replaceCartList([for (final n in names) _line(n)]);
  await tester.pump();
  return cart;
}

/// Deletes 'Mocha' from [Latte, Mocha, Tea] and follows the wipe.
Future<void> _expectWipe(
    WidgetTester tester, CartProvider cart, Finder bin) async {
  final Rect before = tester.getRect(_row('Mocha'));
  final Offset name = tester.getTopLeft(find.text('Mocha'));

  await tester.tap(bin);
  await tester.pumpAndSettle();
  expect(cart.cartList, hasLength(3), reason: 'asks first');
  await tester.tap(find.text('REMOVE'));
  await tester.pump();
  expect(cart.cartList.map((c) => c!.product!.name), ['Latte', 'Tea']);
  expect(cart.amount, 20);

  await tester.pump(kOrderLineWipeDelay);
  await tester.pump(kOrderLineWipe ~/ 2);
  final Rect mid = tester.getRect(_row('Mocha'));
  expect(mid.top, before.top);
  expect(mid.width, before.width);
  expect(mid.height, inExclusiveRange(0, before.height));
  expect(tester.getTopLeft(find.text('Mocha')), name);
  expect(tester.getRect(_row('Tea')).top, closeTo(mid.bottom, 0.01));

  await tester.pumpAndSettle();
  expect(find.text('Mocha'), findsNothing);
  expect(tester.getRect(_row('Tea')).top, closeTo(before.top, 0.01));
  expect(tester.takeException(), isNull);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadKioskTestFonts);
  setUp(() => kLandscapeComboEnabled = false);
  tearDown(() => kLandscapeComboEnabled = true);

  Widget panel() => Align(
        alignment: Alignment.centerRight,
        child: SizedBox(
          width: 350,
          child: Material(
            child: LandscapeOrderPanel(
              s: 1,
              onCheckout: () {},
              onCancelOrder: () {},
              onCoupon: () {},
              onCombo: (_) {},
            ),
          ),
        ),
      );

  testWidgets('order panel: the removed card wipes bottom to top',
      (tester) async {
    final cart = await _pump(tester, panel(), ['Latte', 'Mocha', 'Tea']);
    await _expectWipe(
        tester,
        cart,
        find
            .descendant(of: _row('Mocha'), matching: find.byType(SvgPicture))
            .last);
  });

  testWidgets('order panel: the empty state waits for the last card',
      (tester) async {
    final cart = await _pump(tester, panel(), ['Latte']);
    await tester.tap(find
        .descendant(of: _row('Latte'), matching: find.byType(SvgPicture))
        .last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('REMOVE'));
    await tester.pump();
    expect(cart.cartList, isEmpty);
    expect(find.text('Your order is empty'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('Your order is empty'), findsOneWidget);
  });

  testWidgets('order summary: the removed card wipes bottom to top',
      (tester) async {
    final cart = await _pump(tester, const LandscapeOrderSummaryScreen(),
        ['Latte', 'Mocha', 'Tea']);
    await _expectWipe(
        tester,
        cart,
        find.descendant(
            of: _row('Mocha'), matching: find.byIcon(Icons.delete_outline)));
  });
}
