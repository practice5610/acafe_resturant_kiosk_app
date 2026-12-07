import 'package:acafe_customer/common/models/product_model.dart';
import 'package:acafe_customer/common/providers/product_provider.dart';
import 'package:acafe_customer/common/reposotories/product_repo.dart';
import 'package:acafe_customer/data/datasource/remote/dio/dio_client.dart';
import 'package:acafe_customer/data/datasource/remote/dio/logging_interceptor.dart';
import 'package:acafe_customer/features/auth/domain/reposotories/auth_repo.dart';
import 'package:acafe_customer/features/auth/providers/auth_provider.dart';
import 'package:acafe_customer/features/cart/domain/reposotories/cart_repo.dart';
import 'package:acafe_customer/features/cart/providers/cart_provider.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_auth_repo.dart';
import 'package:acafe_customer/features/kiosk/providers/kiosk_auth_provider.dart';
import 'package:acafe_customer/features/kiosk/screens/kiosk_added_to_cart_screen.dart';
import 'package:acafe_customer/features/kiosk/screens/kiosk_product_customize_sheet.dart';
import 'package:acafe_customer/features/splash/domain/reposotories/splash_repo.dart';
import 'package:acafe_customer/features/splash/providers/splash_provider.dart';
import 'package:acafe_customer/main.dart' show navigatorKey;
import 'package:acafe_customer/utill/app_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/kiosk_layout_harness.dart';

/// Pins the add-ons, variation, cup/can and added-to-cart screens with NO theme
/// saved, in both orientations. The images were captured BEFORE these screens
/// could read a theme, so a failure here means an untouched kiosk changed look.
///
/// Never regenerate them to make a theme change pass. Regenerate only after a
/// deliberate redesign of the screen itself.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(loadKioskTestFonts);

  Product buildProduct() {
    ProductTag allergen(String tag) =>
        ProductTag(tag: tag, isAllergen: true, isKioskFilter: false);
    final List<AddOns> addOns = [
      AddOns(id: 1, name: 'Shot of espresso', price: 1.5, tax: 0),
      AddOns(
          id: 2,
          name: 'Whipped cream',
          price: 0.9,
          tax: 0,
          allergens: [allergen('Milk')]),
      AddOns(id: 3, name: 'Vanilla syrup', price: 0.9, tax: 0),
      AddOns(id: 4, name: 'Sugar free caramel syrup', price: 0, tax: 0),
    ];
    return Product(
      id: 1,
      name: 'Iced Strawberry Latte',
      description: '<p>Milk with strawberry, a touch of vanilla, and ice.</p>',
      image: '',
      price: 5,
      tax: 0,
      discount: 0,
      discountType: 'amount',
      taxType: 'amount',
      tags: [allergen('Nuts')],
      addOns: addOns,
      addOnGroups: [AddOnGroup(id: 1, name: 'Extras', addons: addOns)],
      variations: [
        Variation(
          name: 'Alternative Milk',
          min: 0,
          max: 0,
          isRequired: false,
          isMultiSelect: false,
          variationValues: [
            VariationValue(level: 'Regular', optionPrice: 0),
            VariationValue(level: 'Oat', optionPrice: 0.7),
            VariationValue(level: 'Almond', optionPrice: 0.7),
          ],
        ),
        Variation(
          name: 'Can or cup?',
          min: 1,
          max: 1,
          isRequired: true,
          isMultiSelect: false,
          variationValues: [
            VariationValue(level: 'Cup', optionPrice: 0),
            VariationValue(level: 'Can', optionPrice: 0),
          ],
        ),
      ],
    );
  }

  Future<ProductProvider> pumpCustomize(
      WidgetTester tester, Size viewport) async {
    SharedPreferences.setMockInitialValues({
      AppConstants.kioskDeviceCategory: 'kiosk',
      AppConstants.kioskAllergenTagEnabled: true,
    });
    final prefs = await SharedPreferences.getInstance();
    final dio = DioClient('http://localhost', null,
        loggingInterceptor: LoggingInterceptor(), sharedPreferences: prefs);
    final Product product = buildProduct();
    final picks = ProductProvider(
        productRepo: ProductRepo(dioClient: dio, sharedPreferences: prefs))
      ..initData(product, null)
      ..initProductVariationStatus(product.variations!.length);

    tester.view.physicalSize = viewport;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ProductProvider>.value(value: picks),
          ChangeNotifierProvider<SplashProvider>(
              create: (_) => KioskStubSplashProvider(
                  splashRepo:
                      SplashRepo(dioClient: dio, sharedPreferences: prefs))),
          ChangeNotifierProvider<CartProvider>(
              create: (_) =>
                  CartProvider(cartRepo: CartRepo(sharedPreferences: prefs))),
          ChangeNotifierProvider<KioskAuthProvider>(
              create: (_) => KioskAuthProvider(
                  kioskAuthRepo:
                      KioskAuthRepo(dioClient: dio, sharedPreferences: prefs))),
          ChangeNotifierProvider<AuthProvider>(
              create: (_) => AuthProvider(
                  authRepo:
                      AuthRepo(dioClient: dio, sharedPreferences: prefs))),
        ],
        child: MaterialApp(
          navigatorKey: navigatorKey,
          debugShowCheckedModeBanner: false,
          home: viewport.width > viewport.height
              ? KioskProductCustomizeLandscapeScreen(product: product)
              : KioskProductCustomizeStepScreen(product: product),
        ),
      ),
    );
    await tester.runAsync(() async {
      final BuildContext context = tester.element(find.byType(Navigator).first);
      for (final String asset in const [
        'assets/image/cup.png',
        'assets/image/can.png',
      ]) {
        await precacheImage(AssetImage(asset), context);
      }
    });
    await tester.pump(const Duration(milliseconds: 600));
    return picks;
  }

  Future<void> settle(WidgetTester tester) async {
    for (int i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
  }

  const Map<String, Size> viewports = {
    'portrait': Size(1080, 1920),
    'landscape': Size(1366, 1024),
  };

  viewports.forEach((orientation, viewport) {
    testWidgets('$orientation customize steps, no theme', (tester) async {
      final ProductProvider picks = await pumpCustomize(tester, viewport);
      final Product product = buildProduct();
      Future<void> shot(String name) async {
        await settle(tester);
        await expectLater(find.byType(MaterialApp),
            matchesGoldenFile('goldens/theme_none_${orientation}_$name.png'));
      }

      Future<void> next() async {
        await tester.tap(find.textContaining(RegExp('^NEXT', caseSensitive: false)));
        await settle(tester);
      }

      picks.setCartVariationIndex(0, 1, product, false);
      await shot('variation');

      await next();
      picks.addAddOn(true, 0);
      picks.setAddOnQuantity(true, 0);
      picks.addAddOn(true, 1);
      await shot('addons');

      await next();
      // Required and unanswered: the blocked primary button.
      await shot('vessel_blocked');
      picks.setCartVariationIndex(1, 0, product, false);
      await shot('vessel');

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('$orientation added to cart, no theme', (tester) async {
      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: KioskAddedToCartScreen(heroImage: '', totalLabel: '€8.75'),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1200));
      await expectLater(find.byType(MaterialApp),
          matchesGoldenFile('goldens/theme_none_${orientation}_added.png'));
      await tester.pumpWidget(const SizedBox());
    });
  });
}
