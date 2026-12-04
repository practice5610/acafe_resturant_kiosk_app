import 'dart:io';

import 'package:acafe_customer/common/models/config_model.dart';
import 'package:acafe_customer/common/models/product_model.dart';
import 'package:acafe_customer/common/providers/product_provider.dart';
import 'package:acafe_customer/common/reposotories/product_repo.dart';
import 'package:acafe_customer/data/datasource/remote/dio/dio_client.dart';
import 'package:acafe_customer/data/datasource/remote/dio/logging_interceptor.dart';
import 'package:acafe_customer/features/auth/domain/reposotories/auth_repo.dart';
import 'package:acafe_customer/features/auth/providers/auth_provider.dart';
import 'package:acafe_customer/features/cart/domain/reposotories/cart_repo.dart';
import 'package:acafe_customer/features/cart/providers/cart_provider.dart';
import 'package:acafe_customer/features/coupon/domain/reposotories/coupon_repo.dart';
import 'package:acafe_customer/features/coupon/providers/coupon_provider.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_auth_repo.dart';
import 'package:acafe_customer/features/kiosk/providers/kiosk_auth_provider.dart';
import 'package:acafe_customer/features/splash/domain/reposotories/splash_repo.dart';
import 'package:acafe_customer/features/splash/providers/splash_provider.dart';
import 'package:acafe_customer/main.dart' show navigatorKey;
import 'package:acafe_customer/utill/app_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Shared setup for the "Your choices" popup tests.
class StubSplashProvider extends SplashProvider {
  StubSplashProvider({required super.splashRepo});

  @override
  ConfigModel? get configModel => ConfigModel(
        currencySymbol: '€',
        currencySymbolPosition: 'left',
        decimalPointSettings: 2,
      );

  @override
  BaseUrls? get baseUrls => BaseUrls(
        productImageUrl: 'http://localhost/product',
        addonImageUrl: 'http://localhost/addon',
      );
}

Future<void> loadChoicesFonts() async {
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
    'ScotchDisplay': ['assets/fonts/ScotchDisplay-Light.ttf'],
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

/// A product that exercises every row state of the "Your choices" popups.
Product buildChoicesProduct(
    {double paidMilk = 0.7, String longName = 'Vanilla cold foam'}) {
  AddOns a(int id, String name, double price, {bool isDefault = false}) =>
      AddOns(id: id, name: name, price: price, tax: 0, isDefault: isDefault);
  final List<AddOns> extras = [
    a(1, 'Whipped cream', 0.9),
    a(2, 'Vanilla syrup', 0.9),
    a(3, 'Caramel syrup', 0.9),
    a(4, 'Extra strawberry', 0.9),
    a(5, longName, 0.9),
    a(6, 'Extra blueberry', 0.9),
    a(7, 'Hazelnut syrup', 0.9),
    a(8, 'House ice', 0.5, isDefault: true),
  ];
  final List<AddOns> topping = [a(9, 'Cinnamon', 0.4), a(10, 'Cocoa', 0.4)];
  final List<AddOns> base = [a(11, 'Plain base', 0), a(12, 'Sweet base', 0.2)];
  VariationValue v(String level, double price) =>
      VariationValue(level: level, optionPrice: price);
  Variation group(String name, List<VariationValue> values) => Variation(
      name: name,
      min: 0,
      max: 0,
      isRequired: true,
      isMultiSelect: false,
      variationValues: values);
  return Product(
    id: 1,
    name: 'Iced Strawberry Latte',
    description: '<p>A refreshing treat.</p>',
    image: '',
    price: 6,
    tax: 0,
    discount: 0,
    discountType: 'amount',
    taxType: 'amount',
    addOns: [...extras, ...topping, ...base],
    addOnGroups: [
      AddOnGroup(id: 1, name: 'Extras', addons: extras),
      AddOnGroup(
          id: 2, name: 'Topping', selectionType: 'single', addons: topping),
      AddOnGroup(
          id: 3,
          name: 'Base',
          selectionType: 'single',
          isRequired: true,
          addons: base),
    ],
    variations: [
      group('Milk', [v('Regular milk', 0), v('Oat milk', paidMilk)]),
      group('Cup or can', [v('Cup', 0), v('Can', 0)]),
    ],
  );
}

Future<ChoicesDeps> choicesDeps(
    {bool showImages = true, Product? product}) async {
  SharedPreferences.setMockInitialValues(
      {AppConstants.kioskShowImages: showImages});
  final prefs = await SharedPreferences.getInstance();
  final dio = DioClient('http://localhost', null,
      loggingInterceptor: LoggingInterceptor(), sharedPreferences: prefs);
  final p = product ?? buildChoicesProduct();
  final pp = ProductProvider(
      productRepo: ProductRepo(dioClient: dio, sharedPreferences: prefs))
    ..initData(p, null)
    ..initProductVariationStatus(p.variations!.length);
  return ChoicesDeps(dio, prefs, pp, p);
}

class ChoicesDeps {
  final DioClient dio;
  final SharedPreferences prefs;
  final ProductProvider picks;
  final Product product;
  ChoicesDeps(this.dio, this.prefs, this.picks, this.product);

  /// Regular milk, seven extras (the second twice), the default one, an
  /// optional single pick and the required single pick.
  void selectEverything() {
    picks.setCartVariationIndex(0, 0, product, false);
    for (final i in [0, 1, 2, 3, 4, 5, 6, 8, 10]) {
      picks.addAddOn(true, i);
    }
    picks.setAddOnQuantity(true, 1);
  }

  Widget app(Widget home) => MultiProvider(
        providers: [
          ChangeNotifierProvider<ProductProvider>.value(value: picks),
          ChangeNotifierProvider<SplashProvider>(
              create: (_) => StubSplashProvider(
                  splashRepo:
                      SplashRepo(dioClient: dio, sharedPreferences: prefs))),
          ChangeNotifierProvider<CartProvider>(
              create: (_) =>
                  CartProvider(cartRepo: CartRepo(sharedPreferences: prefs))),
          ChangeNotifierProvider<CouponProvider>(
              create: (_) =>
                  CouponProvider(couponRepo: CouponRepo(dioClient: dio))),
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
            home: home),
      );
}

Future<void> setWindow(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<void> settleChoices(WidgetTester tester) async {
  for (int i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

/// Unmount and let the analytics flush timer fire.
Future<void> drainChoices(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 6));
}
