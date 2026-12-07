import 'dart:convert';
import 'dart:io';

import 'package:acafe_customer/common/models/cart_model.dart';
import 'package:acafe_customer/common/models/config_model.dart';
import 'package:acafe_customer/common/models/kiosk_theme.dart';
import 'package:acafe_customer/common/models/product_model.dart';
import 'package:acafe_customer/common/providers/product_provider.dart';
import 'package:acafe_customer/common/responsive/kiosk_shell.dart';
import 'package:acafe_customer/features/kiosk/screens/kiosk_menu_screen.dart';
import 'package:acafe_customer/data/datasource/remote/dio/dio_client.dart';
import 'package:acafe_customer/data/datasource/remote/dio/logging_interceptor.dart';
import 'package:acafe_customer/features/branch/providers/branch_provider.dart';
import 'package:acafe_customer/features/cart/domain/reposotories/cart_repo.dart';
import 'package:acafe_customer/features/cart/providers/cart_provider.dart';
import 'package:acafe_customer/features/category/domain/category_model.dart';
import 'package:acafe_customer/features/category/providers/category_provider.dart';
import 'package:acafe_customer/features/coupon/providers/coupon_provider.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_deal.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_deal_repo.dart';
import 'package:acafe_customer/features/kiosk/landscape/landscape_routes.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_category_rail.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_order_panel.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_popup.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_product_card.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_menu_search.dart';
import 'package:acafe_customer/features/kiosk/providers/kiosk_auth_provider.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_auth_repo.dart';
import 'package:acafe_customer/features/kiosk/providers/kiosk_deal_provider.dart';
import 'package:acafe_customer/features/language/providers/localization_provider.dart';
import 'package:acafe_customer/features/search/providers/search_provider.dart';
import 'package:acafe_customer/features/splash/providers/splash_provider.dart';
import 'package:acafe_customer/main.dart' show navigatorKey;
import 'package:acafe_customer/utill/app_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _loadFonts() async {
  const Map<String, List<String>> families = {
    'Loew': [
      'assets/fonts/Loew-Regular.ttf',
      'assets/fonts/Loew-Medium.ttf',
      'assets/fonts/Loew-Bold.ttf',
      'assets/fonts/Loew-ExtraBold.ttf',
    ],
    'Swiss721Light': ['assets/fonts/Swiss 721 Light.otf'],
    'NunitoSans': [
      'assets/fonts/NunitoSans-Regular.ttf',
      'assets/fonts/NunitoSans-Medium.ttf',
    ],
  };
  for (final entry in families.entries) {
    final loader = FontLoader(entry.key);
    for (final path in entry.value) {
      loader.addFont(File(path)
          .readAsBytes()
          .then((bytes) => ByteData.view(Uint8List.fromList(bytes).buffer)));
    }
    await loader.load();
  }
}

class _StubSplash extends SplashProvider {
  _StubSplash({required super.splashRepo});
  @override
  ConfigModel? get configModel => ConfigModel(
      currencySymbol: '€',
      currencySymbolPosition: 'left',
      decimalPointSettings: 2);
  @override
  BaseUrls? get baseUrls => BaseUrls(
      productImageUrl: 'http://localhost/p', categoryImageUrl: 'http://localhost/c');
}

class _StubCategory extends CategoryProvider {
  _StubCategory() : super(categoryRepo: null);
  @override
  bool isKioskMenuReadyFor(String localeCode) => true;
  @override
  List<CategoryModel>? get categoryList =>
      [CategoryModel(id: 1, name: 'Matcha', image: '')];
  @override
  String? get selectedSubCategoryId => '1';
  @override
  ProductModel? get categoryProductModel {
    // ProductModel's default ctor has a self-assignment bug (`products =
    // products`), so set the public field directly.
    final model = ProductModel();
    model.products = [
      for (int i = 0; i < 7; i++)
        Product(
            id: i,
            name: 'Drink $i',
            image: '',
            price: 6.0 + i,
            description: 'Tasty drink number $i'),
    ];
    return model;
  }
}

class _StubDeals extends KioskDealProvider {
  _StubDeals(KioskDealRepo repo) : super(dealRepo: repo);
  @override
  List<KioskDeal> get deals => const [];
  @override
  Future<bool> fetchDeals() async => false;
}

class _StubLocalization extends LocalizationProvider {
  _StubLocalization({required super.sharedPreferences, required super.dioClient});
  @override
  Locale get locale => const Locale('en');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadFonts);

  Future<Widget> harness(WidgetTester tester,
      {List<CartModel?>? cartLines,
      Map<String, dynamic>? theme,
      Widget portrait = const Text('PORTRAIT PLACEHOLDER',
          textDirection: TextDirection.ltr)}) async {
    SharedPreferences.setMockInitialValues({
      if (theme != null) ...{
        AppConstants.token: 'tok',
        AppConstants.branch: 7,
        AppConstants.kioskDeviceId: 42,
        AppConstants.kioskDeviceCategory: 'kiosk',
        AppConstants.kioskTheme: jsonEncode(theme),
      },
    });
    final prefs = await SharedPreferences.getInstance();
    final dio = DioClient('http://localhost', null,
        loggingInterceptor: LoggingInterceptor(), sharedPreferences: prefs);
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<CartProvider>(
            create: (_) => CartProvider(cartRepo: CartRepo(sharedPreferences: prefs))
              ..replaceCartList(cartLines ?? const [])),
        ChangeNotifierProvider<CouponProvider>(
            create: (_) => CouponProvider(couponRepo: null)),
        ChangeNotifierProvider<BranchProvider>(
            create: (_) => BranchProvider(splashRepo: null)),
        ChangeNotifierProvider<ProductProvider>(
            create: (_) => ProductProvider(productRepo: null)),
        ChangeNotifierProvider<SplashProvider>(
            create: (_) => _StubSplash(splashRepo: null)),
        ChangeNotifierProvider<KioskAuthProvider>(
            create: (_) => KioskAuthProvider(
                kioskAuthRepo:
                    KioskAuthRepo(dioClient: dio, sharedPreferences: prefs))),
        ChangeNotifierProvider<CategoryProvider>(create: (_) => _StubCategory()),
        ChangeNotifierProvider<SearchProvider>(
            create: (_) => SearchProvider(searchRepo: null)),
        ChangeNotifierProvider<KioskDealProvider>(
            create: (_) => _StubDeals(
                KioskDealRepo(dioClient: dio, sharedPreferences: prefs))),
        ChangeNotifierProvider<LocalizationProvider>(
            create: (_) => _StubLocalization(
                sharedPreferences: prefs, dioClient: dio)),
      ],
      child: MaterialApp(
        navigatorKey: navigatorKey,
        debugShowCheckedModeBanner: false,
        home: Builder(
          builder: (context) => KioskLandscapeSwitch.resolve(
            context,
            '/menu-kiosk',
            portrait,
          ),
        ),
      ),
    );
  }

  const Map<String, Size> sizes = {
    '1366x1024': Size(1366, 1024),
    '1280x800': Size(1280, 800),
    '1024x768': Size(1024, 768),
    '1920x1200': Size(1920, 1200),
    '1920x1080': Size(1920, 1080),
  };



  sizes.forEach((name, size) {
    testWidgets('renders menu + order panel at $name with no overflow',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(await harness(tester));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull);
      // Order panel is present (empty order).
      expect(find.text('MY ORDER'), findsOneWidget);
      expect(find.text('Your order is empty'), findsOneWidget);
      // Products render in the grid.
      expect(find.text('Drink 0'), findsWidgets);
      // Filter pills render.
      expect(find.text('POPULAR'), findsOneWidget);
    });
  });

  testWidgets('every block sits where Figma 2780:250 puts it at 1366x1024',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 1024);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(await harness(tester));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    void expectRect(Finder f, Rect want) {
      final Rect got = tester.getRect(f);
      expect(got.left, closeTo(want.left, 1), reason: 'left of $f');
      expect(got.top, closeTo(want.top, 1), reason: 'top of $f');
      expect(got.width, closeTo(want.width, 1), reason: 'width of $f');
      expect(got.height, closeTo(want.height, 1), reason: 'height of $f');
    }

    expectRect(find.byKey(const Key('landscape-logo-logout')),
        const Rect.fromLTWH(40, 35, 170.2, 44.6));
    expectRect(find.byType(KioskMenuSearch),
        const Rect.fromLTWH(806.8, 33.1, 49.8, 49.8));
    expectRect(find.byKey(const Key('landscape-header-rule')),
        const Rect.fromLTWH(40, 115, 946, 2));
    expectRect(find.byType(LandscapeCategoryRail),
        const Rect.fromLTWH(18, 135, 150, 876));
    expectRect(find.byType(LandscapeOrderPanel),
        const Rect.fromLTWH(1016, 0, 350, 1024));
    expect(tester.getTopLeft(find.text('MY ORDER')).dy, closeTo(60, 1));

    // Three cards per row from the Figma left inset to 12 before the panel (x180..1004).
    final cards = find.byType(LandscapeProductCard);
    final Rect first = tester.getRect(cards.at(0));
    final Rect third = tester.getRect(cards.at(2));
    expect(first.left, closeTo(180, 1));
    expect(first.top, closeTo(182, 1));
    expect(first.width, closeTo(266.7, 1));
    expect(third.top, first.top);
    expect(third.right, closeTo(1004, 1));
    expect(tester.getRect(cards.at(3)).left, closeTo(180, 1));
  });

  testWidgets('on a wider window the grid fills the space between rail and panel',
      (tester) async {
    tester.view.physicalSize = const Size(1920, 1024);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(await harness(tester));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Height limits the scale to 1, so the rail and panel keep 150 and 350.
    final Rect panel = tester.getRect(find.byType(LandscapeOrderPanel));
    expect(panel.width, closeTo(350, 1));
    expect(panel.right, closeTo(1920, 1));
    expect(tester.getRect(find.byType(LandscapeCategoryRail)).width,
        closeTo(150, 1));

    // Three equal cards from the Figma left inset to 12 before the panel.
    final cards = find.byType(LandscapeProductCard);
    final Rect first = tester.getRect(cards.at(0));
    final Rect third = tester.getRect(cards.at(2));
    expect(first.left, closeTo(180, 1));
    expect(third.right, closeTo(panel.left - 12, 1));
    expect(first.width, closeTo((panel.left - 12 - 180 - 2 * 12) / 3, 1));
    expect(third.width, closeTo(first.width, 0.5));
  });

  testWidgets('three quick taps on the logo ask to log out, fewer do nothing',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 1024);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(await harness(tester));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final logo = find.byKey(const Key('landscape-logo-logout'));
    final Offset logoAt = tester.getCenter(logo);
    await tester.tap(logo);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(logo);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(logo);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Log out this device?'), findsNothing);

    for (int i = 0; i < 3; i++) {
      await tester.tap(logo);
      await tester.pump(const Duration(milliseconds: 150));
    }
    // An eager fourth tap lands on the scrim and must not close it again.
    await tester.tapAt(logoAt);
    await tester.pumpAndSettle();
    expect(find.text('Log out this device?'), findsOneWidget);
    expect(find.text('LOG OUT'), findsOneWidget);
    // The "Cancel your order?" card: same width, same place.
    final Rect card = tester.getRect(find.byType(LandscapePopupCard));
    expect(card, const Rect.fromLTWH(363, 389, 640, 246));

    await tester.tap(find.text('CANCEL'));
    await tester.pumpAndSettle();
    expect(find.text('Log out this device?'), findsNothing);
    expect(find.text('MY ORDER'), findsOneWidget);
  });

  group('resize (Phase 3B P1 fix)', () {
    testWidgets(
        'landscape -> narrow portrait-shaped -> landscape never throws and always matches the CURRENT window',
        (tester) async {
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      tester.view.physicalSize = const Size(1366, 1024);
      await tester.pumpWidget(await harness(tester));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
      expect(find.text('MY ORDER'), findsOneWidget); // landscape screen

      // A narrow, portrait-shaped width used to crash this screen: the panel
      // width's clamp(220, maxWidth*0.4) throws once maxWidth < 550 (lower >
      // upper). It must now just show the portrait placeholder, no exception.
      tester.view.physicalSize = const Size(390, 900);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
      expect(find.text('PORTRAIT PLACEHOLDER'), findsOneWidget);
      expect(find.text('MY ORDER'), findsNothing);

      // Back to landscape, still live (no lock to a stale decision).
      tester.view.physicalSize = const Size(1920, 1080);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
      expect(find.text('MY ORDER'), findsOneWidget);
      expect(find.text('PORTRAIT PLACEHOLDER'), findsNothing);
    });

    testWidgets(
        'cart state survives a landscape -> portrait -> landscape resize (same Provider, no re-fetch)',
        (tester) async {
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final cartLines = [
        CartModel(
          6.0,
          6.0,
          const [],
          0,
          1,
          0,
          const [],
          Product(id: 1, name: 'Iced Matcha Latte', image: '', price: 6.0),
          const [],
        ),
      ];

      tester.view.physicalSize = const Size(1366, 1024);
      await tester.pumpWidget(await harness(tester, cartLines: cartLines));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('1 item'), findsOneWidget);

      tester.view.physicalSize = const Size(500, 1000);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);

      tester.view.physicalSize = const Size(1366, 1024);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
      // Same CartProvider instance the whole time (it lives above the
      // switch), so the line the customer added is still there.
      expect(find.text('1 item'), findsOneWidget);
    });
  });

  group('B-03 item just added (toast + highlight)', () {
    testWidgets('adding a product shows the toast and the highlight together',
        (tester) async {
      tester.view.physicalSize = const Size(1366, 1024);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(await harness(tester));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final cart = Provider.of<CartProvider>(
          tester.element(find.text('MY ORDER')),
          listen: false);
      cart.addToCart(
        CartModel(6.0, 6.0, const [], 0, 1, 0, const [],
            Product(id: 1, name: 'Iced Mango Matcha', image: '', price: 6.0), const []),
        null,
        showMessage: false,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.textContaining('Iced Mango Matcha added to your order'),
          findsOneWidget);
      expect(find.text('1 item'), findsOneWidget);

      // Toast is horizontally centered on the MENU pane, not the whole
      // screen (the order panel sits to its right).
      final double toastCenterX =
          tester.getCenter(find.byKey(const Key('landscape-toast'))).dx;
      expect(toastCenterX, lessThan(683)); // < half of 1366 (whole-screen center)
      expect(toastCenterX, closeTo(573, 40));
      final double toastBottomGap =
          1024 - tester.getBottomLeft(find.byKey(const Key('landscape-toast'))).dy;
      expect(toastBottomGap, closeTo(16, 2));

      // Toast + highlight disappear together after the single 3 s timer.
      await tester.pump(const Duration(seconds: 3, milliseconds: 100));
      expect(find.textContaining('added to your order'), findsNothing);
    });

    testWidgets('a panel +/- never shows the toast', (tester) async {
      tester.view.physicalSize = const Size(1366, 1024);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final cartLines = [
        CartModel(6.0, 6.0, const [], 0, 1, 0, const [],
            Product(id: 1, name: 'Iced Mango Matcha', image: '', price: 6.0), const []),
      ];
      await tester.pumpWidget(await harness(tester, cartLines: cartLines));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      await tester.tap(find.text('+').first); // the line's, not the note's
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.textContaining('added to your order'), findsNothing);
    });
  });

  testWidgets(
      'resize with items in the cart and the toast visible: no exception',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    tester.view.physicalSize = const Size(1366, 1024);
    await tester.pumpWidget(await harness(tester));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final cart = Provider.of<CartProvider>(
        tester.element(find.text('MY ORDER')),
        listen: false);
    cart.addToCart(
      CartModel(6.0, 6.0, const [], 0, 1, 0, const [],
          Product(id: 1, name: 'Iced Mango Matcha', image: '', price: 6.0), const []),
      null,
      showMessage: false,
    );
    await tester.pump();
    expect(find.textContaining('added to your order'), findsOneWidget);

    tester.view.physicalSize = const Size(500, 1000);
    await tester.pump();
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(1920, 1080);
    await tester.pump();
    expect(tester.takeException(), isNull);

    // Let the feedback timer fire so no Timer is pending when the test ends.
    await tester.pump(const Duration(seconds: 4));
  });

  // ---- the saved theme (admin > Device > Theme), shared with portrait ------

  TextStyle styleOf(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text).first).style!;

  testWidgets('the saved theme colours the landscape menu', (tester) async {
    tester.view.physicalSize = const Size(1366, 1024);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(await harness(tester, theme: {
      'screen': {'bg': '#102030'},
      'sidebar': {'bg': '#203040', 'text': '#F0E0D0', 'bold': false},
      'name': {'color': '#AA0001', 'font': 'Inter', 'bg': '#AA0002'},
      'description': {'color': '#AA0003', 'bg': '#AA0004'},
      'price': {'color': '#AA0005', 'bg': '#AA0006'},
    }));
    await tester.pump(const Duration(milliseconds: 100));

    expect(tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor,
        const Color(0xFF102030));
    final rail = tester.widget<Container>(find
        .descendant(
            of: find.byType(LandscapeCategoryRail),
            matching: find.byType(Container))
        .first);
    expect((rail.decoration! as BoxDecoration).color, const Color(0xFF203040));
    expect(styleOf(tester, 'MATCHA').color, const Color(0xFFF0E0D0));
    expect(styleOf(tester, 'MATCHA').fontWeight, FontWeight.w500);
    expect(styleOf(tester, 'Drink 0').color, const Color(0xFFAA0001));
    expect(styleOf(tester, 'Drink 0').fontFamily, 'Inter');
    expect(styleOf(tester, 'Tasty drink number 0').color,
        const Color(0xFFAA0003));
    for (final c in [0xFFAA0002, 0xFFAA0004, 0xFFAA0006]) {
      expect(
          find.byWidgetPredicate((w) => w is ColoredBox && w.color == Color(c)),
          findsWidgets);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('a saved size scales the landscape card like the portrait one',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 1024);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(await harness(tester));
    await tester.pump(const Duration(milliseconds: 100));
    final double before = styleOf(tester, 'Drink 0').fontSize!;
    await tester.pumpWidget(const SizedBox());
    // 1.5x the portrait built-in name: 50 px on a 912-px card, in 300ths.
    await tester.pumpWidget(await harness(tester, theme: {
      'name': {'size': 50 * 300 / 912 * 1.5},
    }));
    await tester.pump(const Duration(milliseconds: 100));
    expect(styleOf(tester, 'Drink 0').fontSize! / before, closeTo(1.5, 0.001));
  });

  testWidgets('live theme saves repaint the open menu and never overflow',
      (tester) async {
    for (final Size size in sizes.values) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(await harness(tester, theme: {}));
      await tester.pump(const Duration(milliseconds: 100));
      final auth = Provider.of<KioskAuthProvider>(
          tester.element(find.byType(LandscapeCategoryRail)),
          listen: false);
      for (final String font in kKioskThemeFonts.keys) {
        for (final double px in [6, 40]) {
          final text = {'font': font, 'size': px, 'bg': '#FFEEDD'};
          await auth.applyDeviceSettingsFromRealtime(
              deviceId: 42,
              branchId: 7,
              theme: KioskTheme.fromJson({
                'screen': {'bg': '#102030'},
                'name': text,
                'description': text,
                'price': text,
              }));
          await tester.pump();
          expect(tester.takeException(), isNull, reason: '$size $font $px');
          expect(styleOf(tester, 'Drink 0').fontFamily,
              kKioskThemeFonts[font]!.family);
        }
      }
      // Reset in admin brings the built-in look back at once.
      await auth.applyDeviceSettingsFromRealtime(
          deviceId: 42, branchId: 7, theme: KioskTheme.none);
      await tester.pump();
      expect(
          tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor,
          const Color(0xFFF7F1DE));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('live saves and rotations never break the menu, both ways',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(1080, 1920);
    await tester.pumpWidget(await harness(tester,
        theme: {}, portrait: const KioskShell(child: KioskMenuScreen())));
    await tester.pump(const Duration(milliseconds: 100));
    final auth = Provider.of<KioskAuthProvider>(
        tester.element(find.byType(KioskMenuScreen)),
        listen: false);
    for (final Size size in const [
      Size(1080, 1920),
      Size(1366, 1024),
      Size(768, 1280),
      Size(1920, 1080),
      Size(1080, 1920),
    ]) {
      tester.view.physicalSize = size;
      await tester.pump();
      expect(find.byType(KioskMenuScreen),
          size.height > size.width ? findsOneWidget : findsNothing);
      int n = 0;
      for (final String font in kKioskThemeFonts.keys) {
        for (final double px in [6, 40]) {
          final text = {'font': font, 'size': px, 'bg': '#FFEEDD'};
          n++;
          await auth.applyDeviceSettingsFromRealtime(
              deviceId: 42,
              branchId: 7,
              showCategoryImages: n.isEven,
              categoryColumns: {1: 1 + n % 4},
              theme: KioskTheme.fromJson({
                'screen': {'bg': '#102030'},
                'sidebar': {'bg': '#203040', 'text': '#F0E0D0', 'bold': n.isOdd},
                'name': text,
                'description': text,
                'price': text,
              }));
          await tester.pump();
          expect(tester.takeException(), isNull, reason: '$size $font $px');
        }
      }
      await auth.applyDeviceSettingsFromRealtime(
          deviceId: 42, branchId: 7, theme: KioskTheme.none);
      await tester.pump();
      expect(tester.takeException(), isNull, reason: '$size reset');
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });
}
