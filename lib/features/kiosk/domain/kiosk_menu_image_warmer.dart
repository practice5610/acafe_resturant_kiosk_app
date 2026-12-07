import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'package:acafe_customer/common/models/config_model.dart';
import 'package:acafe_customer/common/models/product_model.dart';
import 'package:acafe_customer/common/widgets/custom_image_widget.dart';
import 'package:acafe_customer/features/category/domain/category_model.dart';
import 'package:acafe_customer/features/category/providers/category_provider.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_deal.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_menu_image_helper.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_trimmed_image.dart';

/// One picture to warm. [trimmed] = drawn by [KioskTrimmedImage], which also
/// needs the photo's visible bounds before it can paint it at its final size.
typedef KioskWarmImage = ({String url, bool trimmed});

/// Loads EVERY picture of the landscape menu ahead of time: products, category
/// thumbnails, option / add-on artwork and deal banners. Once warmed, a
/// category tap or the customize pop-up paints its photos on the first frame.
///
/// Needs no BuildContext, so a pass started on the welcome screen carries on
/// while the menu opens. Only a few pictures load at a time, nearest to the
/// selected category first; pictures already in memory cost nothing.
class KioskMenuImageWarmer {
  KioskMenuImageWarmer._();

  static const int _parallel = 4;

  /// A dead connection must not block the pictures queued behind it.
  static const Duration _perImage = Duration(seconds: 20);

  /// Share of the image cache one pass may fill. Past it, loading more would
  /// only push out the pictures warmed first.
  static const double _cacheShare = 0.95;

  /// Products on screen without scrolling (3 per row), plus one row.
  static const int _firstScreen = 9;

  static int _pass = 0;

  /// Loads one picture; returns its decoded size in bytes, null on failure.
  @visibleForTesting
  static Future<int?> Function(KioskWarmImage image) loader = defaultLoader;

  @visibleForTesting
  static Future<int?> defaultLoader(KioskWarmImage image) =>
      KioskTrimmedImage.warm(image.url, measure: image.trimmed);

  /// Warm the whole menu. A newer call takes over from a running one, so the
  /// category the customer just opened always goes first.
  static Future<void> warmAll(
    CategoryProvider categories,
    BaseUrls? baseUrls, {
    List<KioskDeal> deals = const [],
  }) async {
    if (!CustomImageWidget.showProductImages) return;
    final int pass = ++_pass;
    final List<KioskWarmImage> queue =
        menuImages(categories, baseUrls, deals: deals);
    final int budget =
        (PaintingBinding.instance.imageCache.maximumSizeBytes * _cacheShare)
            .floor();
    int next = 0;
    int bytes = 0;

    Future<void> worker() async {
      while (pass == _pass && next < queue.length && bytes < budget) {
        // Two steps: `bytes += await ...` would read `bytes` before waiting and
        // lose what the other workers added meanwhile.
        final int? size = await _load(queue[next++]);
        bytes += size ?? 0;
      }
    }

    await Future.wait([for (int i = 0; i < _parallel; i++) worker()]);
  }

  /// True when the first screen of [products] can be painted straight away.
  static bool isFirstScreenReady(List<Product> products, BaseUrls? baseUrls) =>
      !CustomImageWidget.showProductImages ||
      _firstScreenUrls(products, baseUrls).every(KioskTrimmedImage.isReady);

  /// Load just the first screen of [products].
  static Future<void> warmFirstScreen(
      List<Product> products, BaseUrls? baseUrls) async {
    if (!CustomImageWidget.showProductImages) return;
    await Future.wait([
      for (final url in _firstScreenUrls(products, baseUrls))
        _load((url: url, trimmed: true)),
    ]);
  }

  static Iterable<String> _firstScreenUrls(
          List<Product> products, BaseUrls? baseUrls) =>
      products
          .take(_firstScreen)
          .map((p) => '${baseUrls?.productImageUrl}/${p.image}')
          .where(KioskTrimmedImage.isMeasurable);

  static Future<int?> _load(KioskWarmImage image) async {
    try {
      return await loader(image).timeout(_perImage);
    } catch (_) {
      return null; // Shown later, the photo loads by itself.
    }
  }

  /// Every picture of the menu once, in the order it should be loaded.
  @visibleForTesting
  static List<KioskWarmImage> menuImages(
    CategoryProvider categories,
    BaseUrls? baseUrls, {
    List<KioskDeal> deals = const [],
  }) {
    final Map<String, KioskWarmImage> images = {};
    void add(String? base, String? file, {required bool trimmed}) {
      final String url = '$base/$file';
      if (base == null || base.isEmpty || file == null) return;
      if (!KioskTrimmedImage.isMeasurable(url)) return;
      images.putIfAbsent(url, () => (url: url, trimmed: trimmed));
    }

    void addCategory(CategoryModel category) {
      final int? id = category.id;
      if (id == null) return;
      final products = categories.kioskProductsForCategoryIds([id]);
      for (final p in products) {
        add(baseUrls?.productImageUrl, p.image, trimmed: true);
      }
      final options = KioskMenuImageHelper.optionImageUrls(
        products,
        productImageBase: baseUrls?.productImageUrl,
        addonImageBase: baseUrls?.addonImageUrl,
      );
      for (final url in options.variations.followedBy(options.addons)) {
        images.putIfAbsent(url, () => (url: url, trimmed: false));
      }
    }

    final List<CategoryModel> list = categories.categoryList ?? const [];
    final int selected = math.max(0,
        list.indexWhere((c) => '${c.id}' == categories.selectedSubCategoryId));

    // What the menu shows first: selected category, banners, rail.
    if (list.isNotEmpty) addCategory(list[selected]);
    for (final deal in deals) {
      add(baseUrls?.dealImageUrl ?? baseUrls?.productImageUrl, deal.image,
          trimmed: false);
    }
    for (final c in list) {
      add(baseUrls?.categoryImageUrl, c.image, trimmed: true);
    }
    // Then outwards from the selected category.
    for (int d = 1; d < list.length; d++) {
      if (selected + d < list.length) addCategory(list[selected + d]);
      if (selected - d >= 0) addCategory(list[selected - d]);
    }
    return images.values.toList();
  }
}
