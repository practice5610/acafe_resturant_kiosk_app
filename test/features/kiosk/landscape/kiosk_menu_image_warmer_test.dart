import 'dart:async';

import 'package:acafe_customer/common/models/config_model.dart';
import 'package:acafe_customer/common/models/product_model.dart';
import 'package:acafe_customer/common/widgets/custom_image_widget.dart';
import 'package:acafe_customer/data/datasource/remote/dio/dio_client.dart';
import 'package:acafe_customer/data/datasource/remote/dio/logging_interceptor.dart';
import 'package:acafe_customer/features/cart/domain/reposotories/cart_repo.dart';
import 'package:acafe_customer/features/cart/providers/cart_provider.dart';
import 'package:acafe_customer/features/category/domain/category_model.dart';
import 'package:acafe_customer/features/category/providers/category_provider.dart';
import 'package:acafe_customer/features/coupon/providers/coupon_provider.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_auth_repo.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_deal_repo.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_menu_image_warmer.dart';
import 'package:acafe_customer/features/kiosk/landscape/screens/landscape_menu_screen.dart';
import 'package:acafe_customer/features/kiosk/providers/kiosk_auth_provider.dart';
import 'package:acafe_customer/features/kiosk/providers/kiosk_deal_provider.dart';
import 'package:acafe_customer/features/language/providers/localization_provider.dart';
import 'package:acafe_customer/features/search/providers/search_provider.dart';
import 'package:acafe_customer/features/splash/providers/splash_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Five categories with two products each; category 3 is selected.
class _Menu extends CategoryProvider {
  _Menu() : super(categoryRepo: null);
  String selected = '3';
  @override
  List<CategoryModel>? get categoryList => [
        for (int c = 1; c <= 5; c++)
          CategoryModel(id: c, name: 'C$c', image: 'c$c.png'),
      ];
  @override
  String? get selectedSubCategoryId => selected;
  @override
  List<Product> kioskProductsForCategoryIds(List<int> ids) => [
        for (final c in ids)
          for (int p = 1; p <= 2; p++)
            Product(id: c * 10 + p, name: 'P', image: 'p$c$p.webp'),
      ];
}

class _ScreenMenu extends _Menu {
  final List<String> swaps = [];
  @override
  bool isKioskMenuReadyFor(String localeCode) => true;
  @override
  ProductModel? get categoryProductModel => ProductModel()..products = [];
  @override
  void setSelectedCategoryHighlight(String categoryID) {
    selected = categoryID;
    notifyListeners();
  }

  @override
  Future<void> selectKioskCategory(String categoryID) async {
    swaps.add(categoryID);
    notifyListeners();
  }
}

class _Splash extends SplashProvider {
  final BaseUrls urls;
  _Splash(this.urls) : super(splashRepo: null);
  @override
  BaseUrls? get baseUrls => urls;
  @override
  ConfigModel? get configModel => ConfigModel(
      currencySymbol: '€',
      currencySymbolPosition: 'left',
      decimalPointSettings: 2);
}

class _Deals extends KioskDealProvider {
  _Deals(KioskDealRepo repo) : super(dealRepo: repo);
  @override
  Future<bool> fetchDeals() async => false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final BaseUrls urls = BaseUrls(
      productImageUrl: 'http://x/p',
      addonImageUrl: 'http://x/a',
      categoryImageUrl: 'http://x/c');

  late List<String> loaded;

  setUp(() {
    loaded = [];
    KioskMenuImageWarmer.loader = (image) async {
      loaded.add(image.url);
      return 1000;
    };
  });

  tearDown(() {
    KioskMenuImageWarmer.loader = KioskMenuImageWarmer.defaultLoader;
    CustomImageWidget.showProductImages = true;
  });

  test('warms every category, the selected one first, nearest next', () async {
    await KioskMenuImageWarmer.warmAll(_Menu(), urls);

    for (int c = 1; c <= 5; c++) {
      expect(loaded, contains('http://x/c/c$c.png'));
      expect(loaded, containsAll(['http://x/p/p${c}1.webp', 'http://x/p/p${c}2.webp']));
    }
    expect(loaded.length, loaded.toSet().length, reason: 'no duplicates');
    expect(loaded.take(2), ['http://x/p/p31.webp', 'http://x/p/p32.webp']);
    expect(loaded.indexOf('http://x/p/p41.webp'),
        lessThan(loaded.indexOf('http://x/p/p51.webp')));
    expect(loaded.indexOf('http://x/p/p21.webp'),
        lessThan(loaded.indexOf('http://x/p/p11.webp')));
  });

  test('one failed picture does not stop the rest', () async {
    KioskMenuImageWarmer.loader = (image) async {
      loaded.add(image.url);
      return image.url.endsWith('p31.webp') ? null : 1000;
    };
    await KioskMenuImageWarmer.warmAll(_Menu(), urls);
    expect(loaded, contains('http://x/p/p52.webp'));
  });

  test('stops before overflowing the image cache', () async {
    final int max = PaintingBinding.instance.imageCache.maximumSizeBytes;
    KioskMenuImageWarmer.loader = (image) async {
      loaded.add(image.url);
      return max ~/ 4;
    };
    await KioskMenuImageWarmer.warmAll(_Menu(), urls);
    expect(loaded.length, lessThan(15));
    expect(loaded.first, 'http://x/p/p31.webp');
  });

  test('a newer pass takes over from a running one', () async {
    final gate = Completer<void>();
    final menu = _Menu();
    KioskMenuImageWarmer.loader = (image) async {
      loaded.add(image.url);
      await gate.future;
      return 1000;
    };
    final first = KioskMenuImageWarmer.warmAll(menu, urls);
    final int started = loaded.length;
    menu.selected = '1';
    final second = KioskMenuImageWarmer.warmAll(menu, urls);
    expect(loaded[started], 'http://x/p/p11.webp');
    gate.complete();
    await Future.wait([first, second]);
    // Only the first pass's in-flight pictures are asked for twice.
    expect(loaded.length, started + 15);
  });

  testWidgets('the landscape menu warms categories nobody has tapped yet, and '
      'a cold tap keeps the old grid until the photos are there',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 1024);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final gate = Completer<void>();
    KioskMenuImageWarmer.loader = (image) async {
      loaded.add(image.url);
      if (image.url.contains('/p5')) await gate.future;
      return 1000;
    };

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final dio = DioClient('http://localhost', null,
        loggingInterceptor: LoggingInterceptor(), sharedPreferences: prefs);
    final menu = _ScreenMenu();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<CartProvider>(
            create: (_) =>
                CartProvider(cartRepo: CartRepo(sharedPreferences: prefs))),
        ChangeNotifierProvider<CouponProvider>(
            create: (_) => CouponProvider(couponRepo: null)),
        ChangeNotifierProvider<CategoryProvider>.value(value: menu),
        ChangeNotifierProvider<SearchProvider>(
            create: (_) => SearchProvider(searchRepo: null)),
        ChangeNotifierProvider<SplashProvider>(
            create: (_) => _Splash(urls)),
        ChangeNotifierProvider<KioskDealProvider>(
            create: (_) => _Deals(
                KioskDealRepo(dioClient: dio, sharedPreferences: prefs))),
        ChangeNotifierProvider<KioskAuthProvider>(
            create: (_) => KioskAuthProvider(
                kioskAuthRepo:
                    KioskAuthRepo(dioClient: dio, sharedPreferences: prefs))),
        ChangeNotifierProvider<LocalizationProvider>(
            create: (_) =>
                LocalizationProvider(sharedPreferences: prefs, dioClient: dio)),
      ],
      child: const MaterialApp(home: LandscapeMenuScreen()),
    ));
    await tester.pump();
    await tester.pump();

    for (int c = 1; c <= 5; c++) {
      expect(loaded, contains('http://x/p/p${c}1.webp'));
    }

    await tester.tap(find.text('C5'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(menu.selected, '5', reason: 'the rail answers at once');
    expect(menu.swaps, isEmpty);

    gate.complete();
    await tester.pump();
    expect(menu.swaps, ['5']);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
  });

  test('a picture-less device loads nothing', () async {
    CustomImageWidget.showProductImages = false;
    await KioskMenuImageWarmer.warmAll(_Menu(), urls);
    expect(loaded, isEmpty);
  });
}
