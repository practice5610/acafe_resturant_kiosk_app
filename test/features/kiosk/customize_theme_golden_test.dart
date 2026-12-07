import 'dart:async';
import 'dart:convert';

import 'package:acafe_customer/common/models/kiosk_theme.dart';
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
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/kiosk_layout_harness.dart';

/// Pins the add-ons, variation, cup/can and added-to-cart screens with NO theme
/// saved, in both orientations. The images were captured BEFORE these screens
/// could read a theme, so a failure here means an untouched kiosk changed look.
/// The landscape steps are the rebuilt sheet (Figma 2780:1162), from b4d93c4.
///
/// Never regenerate them to make a theme change pass. Regenerate only after a
/// deliberate redesign of the screen itself.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(loadKioskTestFonts);

  // The image cache has no platform here: leave every photo "still loading".
  setUp(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) => Completer<Object?>().future));

  // [photos]: options carry a file name, which is what selects the photo grid.
  // The files themselves never load in a test, so the photo area stays blank.
  // [extras]: that many more add-ons, to fill the chosen squares past "+N MORE".
  Product buildProduct({bool photos = false, int extras = 0}) {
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
      for (int i = 0; i < extras; i++)
        AddOns(id: 5 + i, name: 'Extra ${i + 1}', price: 0.5, tax: 0),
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
            VariationValue(
                level: 'Regular',
                optionPrice: 0,
                image: photos ? 'milk.png' : null),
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

  Future<ProductProvider> pumpCustomize(WidgetTester tester, Size viewport,
      {bool photos = false,
      int extras = 0,
      Map<String, dynamic>? theme}) async {
    SharedPreferences.setMockInitialValues({
      AppConstants.kioskDeviceCategory: 'kiosk',
      AppConstants.kioskAllergenTagEnabled: true,
      if (theme != null) AppConstants.kioskTheme: jsonEncode(theme),
    });
    final prefs = await SharedPreferences.getInstance();
    final dio = DioClient('http://localhost', null,
        loggingInterceptor: LoggingInterceptor(), sharedPreferences: prefs);
    final Product product = buildProduct(photos: photos, extras: extras);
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
        await tester
            .tap(find.textContaining(RegExp('^NEXT', caseSensitive: false)));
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

  viewports.forEach((orientation, viewport) {
    testWidgets('$orientation photo options, no theme', (tester) async {
      final ProductProvider picks =
          await pumpCustomize(tester, viewport, photos: true);
      picks.setCartVariationIndex(0, 1, buildProduct(photos: true), false);
      await settle(tester);
      await expectLater(find.byType(MaterialApp),
          matchesGoldenFile('goldens/theme_none_${orientation}_photos.png'));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 6));
    });
  });

  testWidgets('landscape "+N MORE", no theme', (tester) async {
    final ProductProvider picks =
        await pumpCustomize(tester, viewports['landscape']!, extras: 8);
    for (int i = 0; i < 11; i++) {
      picks.addAddOn(true, i);
    }
    picks.setCartVariationIndex(0, 1, buildProduct(extras: 8), false);
    await settle(tester);
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('goldens/theme_none_landscape_more.png'));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });

  // ---- a saved theme --------------------------------------------------------

  // What each text key styles on the variation step, and its built-in portrait
  // size. Both orientations show the same words.
  const Map<String, (String, double)> textKeys = {
    'name': ('Iced Strawberry Latte', 84),
    'description': ('Milk with strawberry, a touch of vanilla, and ice.', 50),
    'price': ('€5.00', 68),
    'title': ('Alternative Milk', 80),
    'badge': ('OPTIONAL', 43.2),
    'helper': ('Choose up to 1', 50),
    'option_name': ('Almond', 46),
    'option_price': ('Included', 40),
    'primary': ('NEXT €5.00', 72),
    'secondary': ('PREVIOUS', 72),
  };

  testWidgets('one saved size scales both orientations by the same ratio',
      (tester) async {
    // How far the screen itself shrinks each text to fit: a size that has room
    // must not change it.
    final Map<String, double> drawn = {};
    Future<Map<String, TextStyle>> styles(
        String orientation, Map<String, dynamic>? theme) async {
      await pumpCustomize(tester, viewports[orientation]!, theme: theme);
      final out = {
        for (final e in textKeys.entries)
          e.key: tester.widget<Text>(find.text(e.value.$1)).style!,
      };
      for (final e in textKeys.entries) {
        final Finder text = find.text(e.value.$1);
        drawn[e.key] =
            tester.getRect(text).height / tester.getSize(text).height;
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 6));
      return out;
    }

    final Map<String, dynamic> saved = {
      'customize': {
        for (final e in textKeys.entries)
          e.key: {'size': e.value.$2 * 1.25 / kKioskThemeUnit},
        'name': {
          'font': 'ScotchDisplay',
          'size': 84 * 1.25 / kKioskThemeUnit,
          'color': '#F2C14E',
        },
      },
    };
    for (final String orientation in viewports.keys) {
      final before = await styles(orientation, null);
      final plain = {...drawn};
      final after = await styles(orientation, saved);
      for (final String key in textKeys.keys) {
        final String reason = '$orientation $key';
        expect(after[key]!.fontSize! / before[key]!.fontSize!,
            closeTo(1.25, 0.001),
            reason: reason);
        expect(drawn[key], closeTo(plain[key]!, 0.01),
            reason: '$reason as drawn');
        // An untouched property keeps the screen's own.
        if (key == 'name') continue;
        expect(after[key]!.color, before[key]!.color, reason: reason);
        expect(after[key]!.fontFamily, before[key]!.fontFamily, reason: reason);
      }
      expect(after['name']!.fontFamily, 'ScotchDisplay');
      expect(after['name']!.color, const Color(0xFFF2C14E));
    }
  });

  testWidgets('every colour key shows on screen in both orientations',
      (tester) async {
    // A colour no built-in part uses, counted in the rendered picture.
    const String probe = '#12F0A7';
    Future<int> pixels(Size viewport, String key, String property) async {
      final picks = await pumpCustomize(tester, viewport, theme: {
        'customize': {
          key: {property: probe},
        },
      });
      picks.setCartVariationIndex(0, 1, buildProduct(), false);
      await settle(tester);
      int count = 0;
      await tester.runAsync(() async {
        final image =
            await captureImage(tester.element(find.byType(MaterialApp)));
        final data = (await image.toByteData())!;
        for (int i = 0; i < data.lengthInBytes; i += 4) {
          if (data.getUint32(i) == 0x12F0A7FF) count++;
        }
        image.dispose();
      });
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 6));
      return count;
    }

    final Map<String, List<String>> keys = {
      'screen': ['bg'],
      'steps': ['bg', 'text'],
      'choices': ['bg', 'text'],
      'option': ['bg'],
      'option_selected': ['bg', 'text'],
      for (final k in textKeys.keys) k: ['bg', 'color'],
    };
    for (final v in viewports.entries) {
      for (final k in keys.entries) {
        for (final String property in k.value) {
          expect(await pixels(v.value, k.key, property), greaterThan(0),
              reason: '${v.key} ${k.key}.$property');
        }
      }
    }
  });

  testWidgets('every text at the largest saved size never overflows',
      (tester) async {
    const Map<String, dynamic> big = {
      'size': 40,
      'color': '#112233',
      'bg': '#FFEEDD'
    };
    final Map<String, dynamic> huge = {
      'customize': {
        for (final k in [
          'name', 'description', 'price', 'title', 'badge', 'helper', //
          'option_name', 'option_price', 'primary', 'secondary'
        ])
          k: big,
      },
      'cart_success': {'title': big, 'subtitle': big, 'total': big},
    };
    for (final Size viewport in const [
      Size(1080, 1920),
      Size(768, 1280),
      Size(1366, 1024),
      Size(1920, 1080),
      Size(1280, 800),
    ]) {
      for (final bool photos in [false, true]) {
        final picks =
            await pumpCustomize(tester, viewport, photos: photos, theme: huge);
        picks.setCartVariationIndex(0, 1, buildProduct(photos: photos), false);
        await settle(tester);
        expect(tester.takeException(), isNull, reason: '$viewport variation');
        for (final step in ['addons', 'vessel']) {
          await tester
              .tap(find.textContaining(RegExp('^NEXT', caseSensitive: false)));
          picks.addAddOn(true, 0);
          await settle(tester);
          expect(tester.takeException(), isNull, reason: '$viewport $step');
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 6));
      }
      await tester.pumpWidget(MaterialApp(
        home: KioskAddedToCartScreen(
            heroImage: '',
            totalLabel: '€128.75',
            theme: KioskTheme.fromJson(huge).cartSuccess),
      ));
      await tester.pump(const Duration(milliseconds: 1200));
      expect(tester.takeException(), isNull, reason: '$viewport added');
      await tester.pumpWidget(const SizedBox());
    }
  });
}
