import 'package:acafe_customer/common/models/cart_model.dart';
import 'package:acafe_customer/common/models/config_model.dart';
import 'package:acafe_customer/common/models/product_model.dart';
import 'package:acafe_customer/common/providers/product_provider.dart';
import 'package:acafe_customer/common/reposotories/product_repo.dart';
import 'package:acafe_customer/data/datasource/remote/dio/dio_client.dart';
import 'package:acafe_customer/data/datasource/remote/dio/logging_interceptor.dart';
import 'package:acafe_customer/features/branch/providers/branch_provider.dart';
import 'package:acafe_customer/features/cart/domain/reposotories/cart_repo.dart';
import 'package:acafe_customer/features/cart/providers/cart_provider.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_auth_repo.dart';
import 'package:acafe_customer/features/kiosk/providers/kiosk_auth_provider.dart';
import 'package:acafe_customer/features/kiosk/screens/kiosk_order_line_card.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_order_line_list.dart';
import 'package:acafe_customer/features/splash/domain/reposotories/splash_repo.dart';
import 'package:acafe_customer/features/splash/providers/splash_provider.dart';
import 'package:acafe_customer/main.dart' show navigatorKey;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubSplash extends SplashProvider {
  _StubSplash({required super.splashRepo});
  @override
  ConfigModel? get configModel => ConfigModel(
        currencySymbol: '€',
        currencySymbolPosition: 'left',
        decimalPointSettings: 2,
      );
  @override
  BaseUrls? get baseUrls => BaseUrls(
        productImageUrl: 'http://localhost/product',
        dealImageUrl: 'http://localhost/deal',
      );
}

CartModel _line(int id) => CartModel(
      10,
      10,
      const [],
      0,
      1,
      0,
      const [],
      Product(
        id: id,
        name: 'Item $id',
        price: 10,
        variations: const [],
        addOns: const [],
        addOnGroups: const [],
      ),
      const [],
    );

Future<CartProvider> _pump(WidgetTester tester, List<int> ids,
    {bool reduceMotion = false}) async {
  tester.view.physicalSize = const Size(1080, 1920);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final dio = DioClient('http://localhost', null,
      loggingInterceptor: LoggingInterceptor(), sharedPreferences: prefs);
  final splashRepo = SplashRepo(dioClient: dio, sharedPreferences: prefs);
  final cart = CartProvider(cartRepo: CartRepo(sharedPreferences: prefs))
    ..replaceCartList([for (final id in ids) _line(id)]);

  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider<SplashProvider>(
          create: (_) => _StubSplash(splashRepo: splashRepo)),
      ChangeNotifierProvider<BranchProvider>(
          create: (_) => BranchProvider(splashRepo: splashRepo)),
      ChangeNotifierProvider<CartProvider>.value(value: cart),
      ChangeNotifierProvider<ProductProvider>(
          create: (_) => ProductProvider(
              productRepo:
                  ProductRepo(dioClient: dio, sharedPreferences: prefs))),
      ChangeNotifierProvider<KioskAuthProvider>(
          create: (_) => KioskAuthProvider(
              kioskAuthRepo:
                  KioskAuthRepo(dioClient: dio, sharedPreferences: prefs))),
    ],
    child: MaterialApp(
      navigatorKey: navigatorKey,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: child!,
      ),
      home: Scaffold(
        body: Consumer<CartProvider>(
          builder: (_, cart, __) => ListView(children: [
            KioskOrderLineList(
              cartList: cart.cartList,
              lineGap: 20,
              lineBuilder: (cart, index, onRemove) => KioskOrderLineCard(
                  s: 0.4, cart: cart, index: index, onRemove: onRemove),
              empty: const Text('EMPTY'),
            ),
          ]),
        ),
      ),
    ),
  ));
  await tester.pump();
  return cart;
}

Finder _card(int id) => find.byWidgetPredicate(
    (w) => w is KioskOrderLineCard && w.cart.product?.id == id);

/// The clipped box around a card: what is actually visible of it.
Rect _visible(WidgetTester tester, int id) => tester.getRect(
    find.ancestor(of: _card(id), matching: find.byType(SizeTransition)).first);

Future<void> _tapBin(WidgetTester tester, int id, String answer) async {
  await tester.tap(
      find.descendant(of: _card(id), matching: find.byType(SvgPicture)).last);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(find.text(answer));
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a removed card wipes bottom to top without moving',
      (tester) async {
    final cart = await _pump(tester, [1, 2, 3]);
    final Rect card = tester.getRect(_card(2));
    final Rect before = _visible(tester, 2);
    final Rect nextBefore = _visible(tester, 3);
    final Element nextElement = tester.element(_card(3));

    await _tapBin(tester, 2, 'REMOVE');
    // Cart and totals are right at once; only the picture is still there.
    expect(cart.cartList.map((c) => c!.product!.id), [1, 3]);
    expect(cart.amount, 20);
    expect(_visible(tester, 2), before);

    await tester.pump(kOrderLineWipeDelay);
    double last = before.bottom;
    for (int i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      final Rect now = _visible(tester, 2);
      expect(tester.getRect(_card(2)), card, reason: 'content stays put');
      expect(now.top, before.top);
      expect(now.bottom, lessThan(last));
      expect(_visible(tester, 3).top, closeTo(now.bottom, 0.01));
      last = now.bottom;
    }

    await tester.pumpAndSettle();
    expect(_card(2), findsNothing);
    expect(_visible(tester, 3).top, closeTo(before.top, 0.01));
    expect(_visible(tester, 3).height, nextBefore.height);
    expect(tester.element(_card(3)), same(nextElement),
        reason: 'the next card must not remount and reload its photo');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the empty state waits for the last card to finish',
      (tester) async {
    final cart = await _pump(tester, [1]);
    await _tapBin(tester, 1, 'REMOVE');
    expect(cart.cartList, isEmpty);
    expect(find.text('EMPTY'), findsNothing);
    await tester.pumpAndSettle();
    expect(_card(1), findsNothing);
    expect(find.text('EMPTY'), findsOneWidget);
  });

  testWidgets('two cards can leave at overlapping times', (tester) async {
    final cart = await _pump(tester, [1, 2, 3]);
    await _tapBin(tester, 1, 'REMOVE');
    // Second one goes before the first has finished.
    final list =
        tester.widget<KioskOrderLineCard>(_card(2));
    list.onRemove!(list.cart);
    cart.removeFromCart(0);
    await tester.pump(const Duration(milliseconds: 100));
    expect(_visible(tester, 1).top, lessThan(_visible(tester, 2).top));
    expect(_visible(tester, 2).top, lessThan(_visible(tester, 3).top));
    await tester.pumpAndSettle();
    expect(_card(1), findsNothing);
    expect(_card(2), findsNothing);
    expect(_card(3), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('KEEP IT leaves the card alone', (tester) async {
    final cart = await _pump(tester, [1, 2]);
    final Rect before = _visible(tester, 1);
    await _tapBin(tester, 1, 'KEEP IT');
    await tester.pumpAndSettle();
    expect(cart.cartList, hasLength(2));
    expect(_visible(tester, 1), before);
  });

  testWidgets('reduced motion removes the card at once', (tester) async {
    await _pump(tester, [1, 2], reduceMotion: true);
    await _tapBin(tester, 1, 'REMOVE');
    await tester.pump();
    expect(_card(1), findsNothing);
  });
}
