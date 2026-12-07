import 'dart:async';
import 'dart:math' as math;

import 'package:acafe_customer/theme/text_legibility.dart';
import 'package:acafe_customer/common/widgets/search_empty_state.dart';
import 'package:acafe_customer/helper/search_input.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:acafe_customer/common/models/cart_model.dart';
import 'package:acafe_customer/common/models/kiosk_theme.dart';
import 'package:acafe_customer/common/models/language_model.dart';
import 'package:acafe_customer/common/models/product_model.dart';
import 'package:acafe_customer/common/responsive/kiosk_responsive.dart';
import 'package:acafe_customer/common/widgets/custom_asset_image_widget.dart';
import 'package:acafe_customer/features/cart/providers/cart_provider.dart';
import 'package:acafe_customer/features/category/providers/category_provider.dart';
import 'package:acafe_customer/features/coupon/providers/coupon_provider.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_allergen.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_cart_totals.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_coupon_helper.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_deal.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_language_offering.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_menu_filter.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_menu_image_warmer.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_translate.dart';
import 'package:acafe_customer/features/kiosk/landscape/landscape_menu_logic.dart';
import 'package:acafe_customer/features/kiosk/landscape/landscape_menu_spec.dart';
import 'package:acafe_customer/features/kiosk/landscape/landscape_metrics.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_allergen_filter.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_cancel_dialog.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_category_rail.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_coupon_dialog.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_language_sheet.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_logout_dialog.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_order_panel.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_product_card.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_scroll_top_fade.dart';
import 'package:acafe_customer/features/kiosk/providers/kiosk_auth_provider.dart';
import 'package:acafe_customer/features/kiosk/providers/kiosk_deal_provider.dart';
import 'package:acafe_customer/features/kiosk/screens/kiosk_deal_detail_screen.dart'
    show openKioskDealDetail;
import 'package:acafe_customer/features/kiosk/widgets/kiosk_deal_banner.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_filter_chip_style.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_logout_button.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_menu_search.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_staff_exit_trigger.dart';
import 'package:acafe_customer/features/pos/widgets/pos_equal_height_row.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_tap.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_upsell_sheet.dart'
    show openKioskCheckout;
import 'package:acafe_customer/features/language/providers/localization_provider.dart';
import 'package:acafe_customer/features/search/providers/search_provider.dart';
import 'package:acafe_customer/features/splash/providers/splash_provider.dart';
import 'package:acafe_customer/helper/router_helper.dart';
import 'package:acafe_customer/utill/app_constants.dart';
import 'package:acafe_customer/utill/styles.dart';

/// Merchandising filter pills (same labels/spelling as the portrait menu;
/// `normalizeKioskTag` maps the seeded "ceromonial" spelling too).
const List<String> _kFilterPillLabels = [
  'POPULAR',
  'SIGNATURE',
  'SEASONAL',
  'SPECIALS',
  'PURE',
  'CEREMONIAL',
];

// The same vectors the Figma frame uses, shared with the portrait header.
const String _kLogoSvg = 'assets/svg/kiosk_portrait_logo.svg';
const String _kSearchSvg = 'assets/svg/kiosk_portrait_search.svg';
const String _kFilterSvg = 'assets/svg/kiosk_portrait_filter.svg';

/// This kiosk's saved theme (admin > Device > Theme), the same one the portrait
/// menu reads. Null field = the built-in look.
KioskTheme _menuTheme(BuildContext context) =>
    context.select<KioskAuthProvider, KioskTheme>((a) => a.portraitTheme);

/// B2 landscape menu (Option B): menu on the left, a persistent order panel on
/// the right, no cart screen. Reuses the shared category/product/cart state and
/// the existing product, checkout, search, filter and language flows; only the
/// composition and the B-03 "item added" feedback are new.
class LandscapeMenuScreen extends StatefulWidget {
  const LandscapeMenuScreen({super.key});

  @override
  State<LandscapeMenuScreen> createState() => _LandscapeMenuScreenState();
}

class _LandscapeMenuScreenState extends State<LandscapeMenuScreen> {
  final Set<String> _selectedTagPills = <String>{};

  /// Inline header search — the same widget and behaviour as the portrait
  /// menu (kiosk_menu_screen.dart): the circle grows into a field in place
  /// and the grid filters across the whole menu; no route push.
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  bool _searchOpen = false;

  void _openSearch() => setState(() => _searchOpen = true);

  void _closeSearch() {
    _searchFocus.unfocus();
    _searchCtrl.clear();
    setState(() => _searchOpen = false);
  }

  void _onSearchFocusChange() {
    // Keyboard dismissed with nothing typed -> fold back to the circle.
    if (!_searchFocus.hasFocus &&
        _searchOpen &&
        _searchCtrl.text.trim().isEmpty) {
      setState(() => _searchOpen = false);
    }
  }

  CartProvider? _cart;
  List<CartModel?> _prevCart = const [];
  int? _highlightIndex;
  String? _toast;
  Timer? _feedbackTimer;

  CategoryProvider? _menu;
  String _warmedProducts = '';

  /// Counts category taps, so a slow one cannot replace a later one.
  int _categoryTap = 0;

  @override
  void initState() {
    super.initState();
    _searchFocus.addListener(_onSearchFocusChange);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadData();
      _cart = Provider.of<CartProvider>(context, listen: false);
      _prevCart = List<CartModel?>.of(_cart!.cartList);
      _cart!.addListener(_onCartChanged);
    });
  }

  @override
  void dispose() {
    _searchFocus.removeListener(_onSearchFocusChange);
    _searchFocus.dispose();
    _searchCtrl.dispose();
    _cart?.removeListener(_onCartChanged);
    _menu?.removeListener(_onMenuChanged);
    _feedbackTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadData() async {
    final category = Provider.of<CategoryProvider>(context, listen: false);
    final locale = Provider.of<LocalizationProvider>(context, listen: false)
        .locale
        .languageCode;
    if (!category.isKioskMenuReadyFor(locale)) {
      await category.ensureKioskMenuReady(localeCode: locale);
    }
    if (!mounted) return;
    _menu = category..addListener(_onMenuChanged);
    _warmImages();
    await Provider.of<KioskDealProvider>(context, listen: false).fetchDeals();
    // Again with the deal banners; everything already loaded is skipped.
    if (mounted) _warmImages();
  }

  /// Load every menu picture in the background, so no category, product or
  /// add-on ever opens on an empty photo.
  void _warmImages() {
    final CategoryProvider category = context.read<CategoryProvider>();
    _warmedProducts = _productImages(category);
    KioskMenuImageWarmer.warmAll(
      category,
      context.read<SplashProvider>().baseUrls,
      deals: context.read<KioskDealProvider>().deals,
    );
  }

  static String _productImages(CategoryProvider category) =>
      category.allPrefetchedProducts.map((p) => '${p.id}:${p.image}').join(',');

  /// A live menu update (new product, replaced photo) warms the new pictures
  /// before the customer reaches them.
  void _onMenuChanged() {
    if (!mounted || _productImages(_menu!) == _warmedProducts) return;
    _warmImages();
  }

  /// B-03: a product added from the menu appends a line; the toast and the
  /// highlighted row appear together and disappear together, 3 s later. A
  /// panel +/- never grows the list, so it never triggers this (see
  /// [landscapeJustAddedIndex]).
  void _onCartChanged() {
    if (_cart == null || !mounted) return;
    final next = _cart!.cartList;
    final int? added = landscapeJustAddedIndex(_prevCart, next);
    _prevCart = List<CartModel?>.of(next);
    if (added == null) return;
    final CartModel? line = added < next.length ? next[added] : null;
    final String name = line?.isDeal == true
        ? (line?.dealTitle ?? line?.product?.name ?? '')
        : (line?.product?.name ?? '');

    _feedbackTimer?.cancel();
    setState(() {
      _highlightIndex = added;
      _toast = kioskTranslate(context, 'landscape_item_added_toast',
              '{product} added to your order')
          .replaceAll('{product}', name);
    });
    _feedbackTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() {
          _highlightIndex = null;
          _toast = null;
        });
      }
    });
  }

  Future<void> _onSelectCategory(int id) async {
    // Picking a category is leaving search (portrait behaviour).
    if (_searchOpen || _searchCtrl.text.isNotEmpty) _closeSearch();
    final category = Provider.of<CategoryProvider>(context, listen: false);
    final baseUrls = context.read<SplashProvider>().baseUrls;
    final int tap = ++_categoryTap;
    category.setSelectedCategoryHighlight('$id');

    // Normally everything is warm and the grid swaps at once. Only a tap that
    // beats the background loading keeps the current grid up for a moment
    // instead of showing cards without photos.
    final List<Product> products = category.kioskProductsForCategoryIds([id]);
    if (!KioskMenuImageWarmer.isFirstScreenReady(products, baseUrls)) {
      await KioskMenuImageWarmer.warmFirstScreen(products, baseUrls)
          .timeout(const Duration(milliseconds: 1200), onTimeout: () {});
      if (!mounted || tap != _categoryTap) return;
    }
    await category.selectKioskCategory('$id');
    if (mounted && tap == _categoryTap) _warmImages();
  }

  /// B-04: YES, CANCEL ends this customer's visit — order, coupon, note,
  /// name and email all go, and the kiosk returns to the start screen in its
  /// default language. Anything else leaves everything as it was.
  Future<void> _onCancelOrder(double s) async {
    final cart = Provider.of<CartProvider>(context, listen: false);
    final coupon = Provider.of<CouponProvider>(context, listen: false);
    final localization =
        Provider.of<LocalizationProvider>(context, listen: false);
    final int count = kioskCartItemCount(cart.cartList);
    final bool confirmed =
        await showLandscapeCancelOrderDialog(context, s: s, itemCount: count);
    if (!confirmed || !mounted) return;
    // Cart + order note, coupon, then the in-memory session (name, email,
    // tip, allergen and upsell memory).
    endKioskCustomerSession(context, cart: cart, coupon: coupon);
    // Default language = English when this device offers it, otherwise the
    // kiosk's usual fallback (never a hard-coded language).
    final LanguageModel fallback = KioskLanguageOffering.selectionFor(
      KioskLanguageOffering.forThisDevice(),
      AppConstants.defaultLanguageCode,
    );
    if (fallback.languageCode != localization.locale.languageCode) {
      await localization.setKioskLanguage(
        Locale(fallback.languageCode!, fallback.countryCode),
      );
      if (!mounted) return;
    }
    // Back to the existing start screen (SCOPE: B1 stays portrait for now).
    // Hitting a start path also releases the Phase-1 orientation latch.
    context.go(RouterHelper.kioskWelcomeScreen);
  }

  /// B-08/09/10 — the landscape "Add a coupon" pop-up (Figma TABLET option B,
  /// nodes 2305:7603/7939/8275), a small modal over the menu rather than the
  /// portrait's full-screen coupon flow.
  Future<void> _onCoupon(BuildContext context) async {
    final cart = Provider.of<CartProvider>(context, listen: false);
    final coupon = Provider.of<CouponProvider>(context, listen: false);
    final double total = kioskPayableTotal(cart.cartList, coupon.discount ?? 0);
    await showLandscapeCouponDialog(context, orderAmount: total);
  }

  @override
  Widget build(BuildContext context) {
    final Color page =
        _menuTheme(context).screenBg ?? LandscapeMenuSpec.page;
    return Scaffold(
      backgroundColor: page,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) {
            final double s = LandscapeMetrics.scaleFor(c.maxWidth, c.maxHeight);
            // Target 350*s, floored at 220 so the panel stays usable, capped
            // at 40% of the available width so it can never crowd out the
            // menu. The cap must win the clamp when the window is narrow
            // (upper < 220) — `num.clamp` throws if lower > upper, which is
            // exactly what crashed this screen while it was briefly shown at
            // a narrow (near-portrait) width during a resize.
            final double panelUpper = math.max(c.maxWidth * 0.4, 0.0);
            final double panelLower = math.min(220.0, panelUpper);
            final double panelWidth = (LandscapeMenuSpec.panelWidth * s)
                .clamp(panelLower, panelUpper);
            return Stack(
              children: [
                Row(
                  children: [
                    Expanded(child: _menuArea(s, page)),
                    SizedBox(
                      width: panelWidth,
                      child: LandscapeOrderPanel(
                        s: s,
                        highlightIndex: _highlightIndex,
                        onCheckout: () => openKioskCheckout(context),
                        onCancelOrder: () => _onCancelOrder(s),
                        onCoupon: () => _onCoupon(context),
                        // The deal page the promo banner opens: the customer
                        // picks each product's options and adds it there.
                        onCombo: (deal) => openKioskDealDetail(context, deal),
                      ),
                    ),
                  ],
                ),
                if (_toast != null)
                  _ToastBar(s: s, message: _toast!, panelWidth: panelWidth),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _menuArea(double s, Color page) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(
          s: s,
          search: KioskMenuSearch(
            // KioskMenuSearch sizes its glyphs/text against a 124 design-px
            // circle; derive its scale from our diameter.
            s: LandscapeMenuSpec.circle * s / 124,
            diameter: LandscapeMenuSpec.circle * s,
            expandedWidth: LandscapeMenuSpec.searchExpandedWidth * s,
            ringStroke: LandscapeMenuSpec.ringStroke * s,
            iconAsset: _kSearchSvg,
            iconSize: LandscapeMenuSpec.searchIcon * s,
            open: _searchOpen,
            controller: _searchCtrl,
            focusNode: _searchFocus,
            onOpen: _openSearch,
            onClose: _closeSearch,
          ),
        ),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.only(
                    left: LandscapeMenuSpec.railLeft * s,
                    bottom: LandscapeMenuSpec.railBottom * s),
                child: LandscapeCategoryRail(s: s, onSelect: _onSelectCategory),
              ),
              Expanded(child: _gridColumn(s, page)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _gridColumn(double s, Color page) {
    // The scroll area starts right at the rail so card shadows are not cut;
    // the Figma inset to the first card is padding inside it.
    final double left = (LandscapeMenuSpec.gridLeft -
            LandscapeMenuSpec.railLeft -
            LandscapeMenuSpec.railWidth) *
        s;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.only(
              left: left, right: LandscapeMenuSpec.headerRight * s),
          child: _FilterPills(
            s: s,
            selected: _selectedTagPills,
            onToggle: (label) => setState(() {
              if (!_selectedTagPills.remove(label)) {
                _selectedTagPills.add(label);
              }
            }),
          ),
        ),
        Expanded(
          child: Stack(
            children: [
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _searchCtrl,
                builder: (context, value, _) => _ProductGrid(
                  s: s,
                  leftInset: left,
                  tagFilters: _selectedTagPills,
                  searchQuery: sanitizeSearchQuery(value.text),
                ),
              ),
              // Figma "Bottom fade": transparent -> page colour.
              // Ignores pointer events so scroll/taps reach the grid.
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: LandscapeMenuSpec.fadeHeight * s,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          page.withValues(alpha: 0),
                          page,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Header band (0..135 in Figma): A/CAFÉ wordmark left, search / filter /
/// language circles right, a black rule under both. Placed by absolute Figma
/// positions; the search circle really does sit 1.6 px lower than the others.
class _Header extends StatelessWidget {
  final double s;
  final Widget search;
  const _Header({required this.s, required this.search});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: LandscapeMenuSpec.bodyTop * s,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: LandscapeMenuSpec.logoLeft * s,
            top: LandscapeMenuSpec.logoTop * s,
            child: _LogoTrigger(s: s),
          ),
          Positioned(
            right: LandscapeMenuSpec.filterRight * s,
            top: LandscapeMenuSpec.circleTop * s,
            child: _RingButton(
              diameter: LandscapeMenuSpec.circle * s,
              stroke: LandscapeMenuSpec.ringStroke * s,
              // The landscape menu has ONE filter: allergens (Figma
              // 2780:5413). No sort / price / tag sheet here.
              onTap: () => showLandscapeAllergenFilter(context, s: s),
              child: CustomAssetImageWidget(
                _kFilterSvg,
                width: LandscapeMenuSpec.filterIcon * s,
                height: LandscapeMenuSpec.filterIcon * s,
              ),
            ),
          ),
          Positioned(
            right: LandscapeMenuSpec.headerRight * s,
            top: LandscapeMenuSpec.circleTop * s,
            child: _HeaderLanguageFlag(s: s),
          ),
          Positioned(
            right: LandscapeMenuSpec.searchRight * s,
            top: LandscapeMenuSpec.searchTop * s,
            child: search,
          ),
          Positioned(
            key: const Key('landscape-header-rule'),
            left: LandscapeMenuSpec.logoLeft * s,
            right: LandscapeMenuSpec.headerRight * s,
            top: LandscapeMenuSpec.ruleTop * s,
            height: LandscapeMenuSpec.ruleHeight * s,
            child: const ColoredBox(color: Colors.black),
          ),
        ],
      ),
    );
  }
}

/// The wordmark carries the staff controls behind three quick taps, so a
/// customer never meets them: on a POS till serving as a kiosk the way back to
/// POS, everywhere else the "Log out this device?" pop-up.
class _LogoTrigger extends StatelessWidget {
  final double s;
  const _LogoTrigger({required this.s});

  Future<void> _onLogout(BuildContext context) async {
    final bool confirmed = await showLandscapeLogoutDialog(context, s: s);
    if (confirmed && context.mounted) await logoutKioskDevice(context);
  }

  @override
  Widget build(BuildContext context) {
    final Widget logo = CustomAssetImageWidget(
      _kLogoSvg,
      width: LandscapeMenuSpec.logoWidth * s,
      height: LandscapeMenuSpec.logoHeight * s,
    );
    final bool kioskMode =
        context.select<KioskAuthProvider, bool>((a) => a.kioskModeActive);
    return kioskMode
        ? KioskStaffExitTrigger(child: logo)
        : KioskTripleTap(
            key: const Key('landscape-logo-logout'),
            onTriggered: () => _onLogout(context),
            child: logo,
          );
  }
}

/// Clear circle with a black ring drawn outside its [diameter].
class _RingButton extends StatelessWidget {
  final double diameter;
  final double stroke;
  final VoidCallback onTap;
  final Widget child;
  const _RingButton({
    required this.diameter,
    required this.stroke,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return KioskTap(
      onTap: onTap,
      child: Container(
        width: diameter,
        height: diameter,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: Colors.black,
            width: stroke,
            strokeAlign: BorderSide.strokeAlignOutside,
          ),
        ),
        child: child,
      ),
    );
  }
}

/// The selected language's flag, clipped into a ringed circle.
class _HeaderLanguageFlag extends StatelessWidget {
  final double s;
  const _HeaderLanguageFlag({required this.s});

  @override
  Widget build(BuildContext context) {
    final String code =
        Provider.of<LocalizationProvider>(context).locale.languageCode;
    final language = AppConstants.languages.firstWhere(
      (l) => l.languageCode == code,
      orElse: () => AppConstants.languages.first,
    );
    final double px = LandscapeMenuSpec.flag * s;
    return _RingButton(
      diameter: px,
      stroke: LandscapeMenuSpec.flagStroke * s,
      onTap: () => showLandscapeLanguageSheet(context, s: s),
      child: ClipOval(
        child: Image.asset(
          language.imageUrl!,
          width: px,
          height: px,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.high,
        ),
      ),
    );
  }
}

/// One row, as in Figma; it scales down just enough to stay on one line when
/// the window leaves less room than the labels need.
class _FilterPills extends StatelessWidget {
  final double s;
  final Set<String> selected;
  final ValueChanged<String> onToggle;
  const _FilterPills(
      {required this.s, required this.selected, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    const double font = KioskFilterChipStyle.refFont;
    return SizedBox(
      height: KioskFilterChipStyle.height(font * s),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (int i = 0; i < _kFilterPillLabels.length; i++) ...[
              if (i > 0) SizedBox(width: KioskFilterChipStyle.gap(font * s)),
              _Pill(
                fontSize: font * s,
                label: _kFilterPillLabels[i],
                selected: selected.contains(_kFilterPillLabels[i]),
                onTap: () => onToggle(_kFilterPillLabels[i]),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final double fontSize;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _Pill(
      {required this.fontSize,
      required this.label,
      required this.selected,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return KioskTap(
      onTap: onTap,
      child: Container(
        height: KioskFilterChipStyle.height(fontSize),
        alignment: Alignment.center,
        padding: KioskFilterChipStyle.padding(fontSize),
        decoration: KioskFilterChipStyle.decoration(
            selected: selected, fontSize: fontSize),
        child: Text(
          label,
          style: loewMedium.copyWith(
              fontSize: fontSize,
              height: 1.0,
              letterSpacing: 0,
              color: KioskFilterChipStyle.textColor(selected)),
        ),
      ),
    );
  }
}

/// Reuses the exact portrait data derivation: the selected category's products
/// run through the shared tag and allergen filters, with the promo banner
/// inserted after the first row (Figma 2780:389).
class _ProductGrid extends StatelessWidget {
  final double s;
  final double leftInset;
  final Set<String> tagFilters;
  final String searchQuery;
  const _ProductGrid(
      {required this.s,
      required this.leftInset,
      required this.tagFilters,
      this.searchQuery = ''});

  @override
  Widget build(BuildContext context) {
    final bool showImages = context.watch<KioskAuthProvider>().showImages;
    final KioskTheme theme = _menuTheme(context);
    return ListenableBuilder(
      listenable: KioskAllergenPreferences.instance,
      builder: (context, _) => Consumer2<CategoryProvider, SearchProvider>(
        builder: (context, category, search, _) {
          // Same derivation as the portrait grid: a search query spans the
          // whole menu, then the filter sheet's sort/price apply.
          final bool searching = searchQuery.isNotEmpty;
          final bool filtersActive =
              searching || kioskMenuFiltersActive(category, search);
          List<Product> products = searching
              ? filterKioskProducts(
                  products: searchKioskProducts(
                      category.allPrefetchedProducts, searchQuery),
                  searchProvider: search,
                )
              : filtersActive
                  ? applyKioskMenuFilters(
                      categoryProvider: category, searchProvider: search)
                  : (category.categoryProductModel?.products ?? const []);
          products = filterKioskProductsByTag(
              products: products, pillLabels: tagFilters);
          products = filterKioskProductsByAllergens(
              products: products,
              avoided: KioskAllergenPreferences.instance.avoided);

          if (category.categoryProductModel == null && !filtersActive) {
            return const Center(child: CircularProgressIndicator());
          }
          if (products.isEmpty) {
            if (searching) {
              return SearchEmptyState(
                message:
                    '${kioskTranslate(context, 'no_search_results', 'No products found for')} \u201C${echoSearchTerm(searchQuery)}\u201D',
                style:
                    loewBold.copyWith(fontSize: 18 * s, color: TextTones.hint),
                iconSize: 56 * s,
                gap: 12 * s,
                padding: 16 * s,
              );
            }
            return Center(
              child: Text(
                kioskTranslate(context, 'no_items', 'No items'),
                style:
                    loewBold.copyWith(fontSize: 18 * s, color: Colors.black54),
              ),
            );
          }
          return _grid(context, products, showImages, theme);
        },
      ),
    );
  }

  Widget _grid(BuildContext context, List<Product> products, bool showImages,
      KioskTheme theme) {
    return LayoutBuilder(
      builder: (context, c) {
        final double right = LandscapeMenuSpec.gridRight * s;
        final double gap = LandscapeMenuSpec.gridGap * s;
        final EdgeInsets inset = EdgeInsets.only(left: leftInset, right: right);
        // Columns: UNCHANGED logic — landscape is pinned to 3 per row through
        // the shared factory's min/max (no per-device setting exists for
        // landscape; see git history for the Figma B-01 reasoning).
        const int kColumns = 3;
        final geo = KioskProductGridGeometry.resolve(
          areaWidth: math.max(c.maxWidth - inset.horizontal, 1.0),
          gap: gap,
          landscape: true,
          showImages: showImages,
          minColumns: kColumns,
          maxColumns: kColumns,
        );
        final int columns = geo.columns;
        final double tileWidth = math.max(geo.tileWidth, 1.0);

        final int firstCount = math.min(columns, products.length);
        final List<Product> rest = products.sublist(firstCount);

        // Rows of equal-height, content-sized cards (portrait grid): each row
        // is as tall as its tallest card; a short last row stays left aligned.
        Widget rows(List<Product> list) {
          final int rowCount = (list.length + columns - 1) ~/ columns;
          return SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, r) {
                final int start = r * columns;
                final int end = math.min(start + columns, list.length);
                return Padding(
                  padding: EdgeInsets.only(top: r == 0 ? 0 : gap),
                  child: PosEqualHeightRow(
                    columns: columns,
                    spacing: gap,
                    children: [
                      for (final p in list.sublist(start, end))
                        LandscapeProductCard(
                            tileWidth: tileWidth,
                            product: p,
                            showImages: showImages,
                            theme: theme),
                    ],
                  ),
                );
              },
              childCount: rowCount,
            ),
          );
        }

        return Consumer<KioskDealProvider>(
          builder: (context, dealsProvider, _) {
            List<KioskDeal> deals = const <KioskDeal>[];
            try {
              deals = dealsProvider.deals;
            } catch (_) {}
            final bool showPromo = deals.isNotEmpty && showImages;
            final int splitAt = showPromo ? firstCount : products.length;
            final List<Product> tail = showPromo ? rest : const <Product>[];

            // The gap above the first row scrolls away with it, so without
            // this the cards are cut flush against the filter pills. Keeps
            // that gap clear and dissolves the cards into the page instead;
            // invisible at rest, mirrors the bottom fade.
            return LandscapeScrollTopFade(
              color: theme.screenBg ?? LandscapeMenuSpec.page,
              solidHeight: LandscapeMenuSpec.pillsToGrid * s,
              fadeHeight: LandscapeMenuSpec.topFadeHeight * s,
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding:
                        inset.copyWith(top: LandscapeMenuSpec.pillsToGrid * s),
                    sliver: rows(products.sublist(0, splitAt)),
                  ),
                  if (showPromo)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: inset.copyWith(top: gap),
                        child: KioskDealPromoBanner(
                          s: s,
                          deals: deals,
                          radius: LandscapeMenuSpec.bannerRadius * s,
                        ),
                      ),
                    ),
                  if (tail.isNotEmpty)
                    SliverPadding(
                      padding: inset.copyWith(top: gap),
                      sliver: rows(tail),
                    ),
                  // Room for the last row to scroll clear of the bottom fade.
                  SliverToBoxAdapter(
                      child:
                          SizedBox(height: LandscapeMenuSpec.fadeHeight * s)),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// B-03 toast: a dark pill with a green dot, centred near the bottom of the
/// menu, shown for 3 s above the grid.
/// Figma B-03 toast (`2305:4353`): bg #0D0D0D, pill radius 40, 26/16 padding,
/// 12 gap, a 26px circle asset + one line of text. Centered on the MENU
/// PANE only (x180..1004 at the 1366 reference, center ≈592) — [panelWidth]
/// is subtracted from the right edge so it never centers across the order
/// panel too. `IgnorePointer` so it never blocks a tap on the grid beneath it.
class _ToastBar extends StatelessWidget {
  final double s;
  final String message;
  final double panelWidth;
  const _ToastBar(
      {required this.s, required this.message, required this.panelWidth});

  @override
  Widget build(BuildContext context) {
    // Centered on the grid column, not the whole left area or the screen.
    return Positioned(
      left: LandscapeMenuSpec.gridLeft * s,
      right: panelWidth + LandscapeMenuSpec.gridRight * s,
      bottom: 16 * s,
      child: IgnorePointer(
        child: Center(
          child: Container(
            key: const Key('landscape-toast'),
            padding: EdgeInsets.symmetric(horizontal: 26 * s, vertical: 16 * s),
            decoration: BoxDecoration(
              color: const Color(0xFF0D0D0D),
              borderRadius: BorderRadius.circular(40 * s),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SvgPicture.asset(
                  'assets/svg/landscape_toast_circle.svg',
                  width: 26 * s,
                  height: 26 * s,
                ),
                SizedBox(width: 12 * s),
                Text(
                  message,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      loewBold.copyWith(fontSize: 17 * s, color: Colors.white),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
