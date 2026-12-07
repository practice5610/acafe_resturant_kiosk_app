import 'package:acafe_customer/common/widgets/search_empty_state.dart';
import 'package:acafe_customer/helper/search_input.dart';
import 'package:flutter/material.dart';
import 'package:acafe_customer/common/models/kiosk_theme.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_staff_exit_trigger.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_language_sheet.dart';
import 'package:acafe_customer/common/models/cart_model.dart';
import 'package:acafe_customer/common/models/product_model.dart';
import 'package:acafe_customer/common/responsive/kiosk_layout.dart';
import 'package:acafe_customer/common/responsive/kiosk_responsive.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_logout_button.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_menu_search.dart';
import 'package:acafe_customer/common/widgets/custom_image_widget.dart';
import 'package:acafe_customer/features/cart/providers/cart_provider.dart';
import 'package:acafe_customer/features/category/providers/category_provider.dart';
import 'package:acafe_customer/features/coupon/providers/coupon_provider.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_deal_banner.dart';
import 'package:acafe_customer/common/widgets/custom_asset_image_widget.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_trimmed_image.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_product_card.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_tap.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_menu_image_helper.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_product_image_helper.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_allergen.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_deal.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_menu_filter.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_translate.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_session.dart';
// Used only by the commented-out manager-access lock below (ownership
// moved to POS Settings). Restore together with that block.
import 'package:acafe_customer/features/kiosk/providers/kiosk_auth_provider.dart';
import 'package:acafe_customer/features/pos/domain/pos_category_layout.dart';
import 'package:acafe_customer/features/kiosk/providers/kiosk_deal_provider.dart';
import 'package:acafe_customer/features/kiosk/screens/kiosk_allergen_filter_screen.dart';
import 'package:acafe_customer/features/pos/widgets/pos_equal_height_row.dart';
// Used only by the commented-out manager-access lock below (ownership
// moved to POS Settings). Restore together with that block.
// import 'package:acafe_customer/features/kiosk/widgets/kiosk_pin_entry_sheet.dart';
import 'package:acafe_customer/features/language/providers/localization_provider.dart';
import 'package:acafe_customer/features/search/providers/search_provider.dart';
import 'package:acafe_customer/features/splash/providers/splash_provider.dart';
import 'package:acafe_customer/helper/price_converter_helper.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_upsell_sheet.dart';
import 'package:acafe_customer/localization/language_constrants.dart';
import 'package:acafe_customer/utill/app_constants.dart';
import 'package:acafe_customer/utill/images.dart';
import 'package:acafe_customer/utill/styles.dart';
import 'package:provider/provider.dart';

import 'package:acafe_customer/features/kiosk/theme/kiosk_tokens.dart';

// ===========================================================================
// KIOSK MENU (PORTRAIT): Figma POS file, node 2660:893 "02 Menu".
//
// RESPONSIVENESS MODEL: one unit `u = width / 2572` (the Figma frame width,
// [KioskSpacing.frameWidth]). Every size on this screen is a Figma px value
// times `u`, so a 1080x1920 kiosk is a proportional copy of the frame. The
// category panel and the product grid scroll independently; the header and
// the bottom bar stay put. Landscape /menu-kiosk is LandscapeMenuScreen and
// does not use this file.
// ===========================================================================

// Filter pills, left to right as in Figma. Tapping one filters the current
// category to products carrying that tag (normalizeKioskTag maps both the old
// "CEROMONIAL" and this spelling to the seeded "ceremonial" tag).
const List<String> _kFilterPillLabels = [
  'POPULAR',
  'SIGNATURE',
  'SEASONAL',
  'SPECIALS',
  'PURE',
  'CEREMONIAL',
];

const String _kLogoSvg = 'assets/svg/kiosk_portrait_logo.svg';
const String _kSearchSvg = 'assets/svg/kiosk_portrait_search.svg';
const String _kFilterSvg = 'assets/svg/kiosk_portrait_filter.svg';

/// Search / filter ring stroke (Figma Ellipse 13), drawn outside the circle.
const double _kRingStroke = 6;

/// Flag ring stroke (Figma "Frame"), drawn outside the circle.
const double _kFlagRingStroke = 5;

/// Removes the overscroll glow/stretch so dragging the grid past its top edge
/// doesn't paint a grey "shadow" over the page (matches a clean kiosk look).
/// Also drops the scrollbar the root MaterialScrollBehavior auto-adds on
/// desktop/web (kiosk is touch-driven; no drag handle should show on the
/// product grid).
class _NoGlowScrollBehavior extends ScrollBehavior {
  const _NoGlowScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
          BuildContext context, Widget child, ScrollableDetails details) =>
      child;

  @override
  Widget buildScrollbar(
          BuildContext context, Widget child, ScrollableDetails details) =>
      child;
}

/// Kiosk main menu: centered brand bar on top, a vertical category rail (white
/// image cards) on the left and a responsive 3-column product grid on the
/// right, with a fixed full-width cart bar pinned to the bottom.
class KioskMenuScreen extends StatefulWidget {
  const KioskMenuScreen({super.key});

  @override
  State<KioskMenuScreen> createState() => _KioskMenuScreenState();
}

class _KioskMenuScreenState extends State<KioskMenuScreen> {
  LocalizationProvider? _localization;
  String? _lastLocale;

  /// Pills the customer has toggled on. Multi-select: the grid shows products
  /// carrying ANY of them (see [filterKioskProductsByTag]).
  final Set<String> _selectedTagPills = <String>{};

  /// Inline top-bar search (replaces the old push to the search route).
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

  @override
  void initState() {
    super.initState();
    _localization = Provider.of<LocalizationProvider>(context, listen: false);
    _lastLocale = _localization!.locale.languageCode;
    // Refetch menu data when the language changes while this screen is open, so
    // the product grid updates instantly (not only after navigating away/back).
    _localization!.addListener(_onLocaleChanged);
    _searchFocus.addListener(_onSearchFocusChange);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadData());
  }

  @override
  void dispose() {
    _localization?.removeListener(_onLocaleChanged);
    _searchFocus.removeListener(_onSearchFocusChange);
    _searchFocus.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onLocaleChanged() {
    final code = _localization?.locale.languageCode;
    if (code != null && code != _lastLocale) {
      _lastLocale = code;
      _reloadForLocale();
    }
  }

  /// Re-pull the category list and the currently-selected category's products
  /// in the new locale (the X-localization header is already updated by then).
  Future<void> _reloadForLocale() async {
    if (!mounted) return;
    final categoryProvider =
        Provider.of<CategoryProvider>(context, listen: false);
    final locale = Provider.of<LocalizationProvider>(context, listen: false)
        .locale
        .languageCode;
    await categoryProvider.prefetchKioskMenu(localeCode: locale, force: true);
    if (!mounted) return;
    Provider.of<KioskDealProvider>(context, listen: false).fetchDeals();
    KioskMenuImageHelper.precacheAroundSelected(
      context,
      categoryProvider,
      Provider.of<SplashProvider>(context, listen: false),
      showImages: context.read<KioskAuthProvider>().showImages,
      includeOptions: true,
    );
  }

  Future<void> _loadData() async {
    final categoryProvider =
        Provider.of<CategoryProvider>(context, listen: false);
    final locale = Provider.of<LocalizationProvider>(context, listen: false)
        .locale
        .languageCode;
    final splash = Provider.of<SplashProvider>(context, listen: false);

    // Prefetched on the welcome screen — render from cache, no extra network hit.
    if (categoryProvider.isKioskMenuReadyFor(locale)) {
      KioskMenuImageHelper.precacheAroundSelected(
          context, categoryProvider, splash,
          showImages: context.read<KioskAuthProvider>().showImages,
          includeOptions: true);
      Provider.of<KioskDealProvider>(context, listen: false).fetchDeals();
      return;
    }

    // Edge case: deep-linked to /menu-kiosk without visiting welcome first.
    await categoryProvider.ensureKioskMenuReady(localeCode: locale);
    if (!mounted) return;
    Provider.of<KioskDealProvider>(context, listen: false).fetchDeals();
    KioskMenuImageHelper.precacheAroundSelected(
        context, categoryProvider, splash,
        showImages: context.read<KioskAuthProvider>().showImages,
        includeOptions: true);
  }

  Future<void> _onSelectCategory(int id) async {
    // Picking a category is leaving search.
    if (_searchOpen || _searchCtrl.text.isNotEmpty) _closeSearch();
    final categoryProvider =
        Provider.of<CategoryProvider>(context, listen: false);
    final splash = Provider.of<SplashProvider>(context, listen: false);

    // 1) Highlight the tapped category immediately (responsive), while the
    //    current grid stays on screen.
    categoryProvider.setSelectedCategoryHighlight('$id');

    // 2) Warm the target category's images BEFORE swapping the grid, so the new
    //    products appear already-decoded — no shimmer/fade. Bounded by a timeout
    //    so a cold first load still swaps promptly (falling back to a skeleton).
    final targetProducts = categoryProvider.kioskProductsForCategoryIds([id]);
    await KioskMenuImageHelper.precacheProducts(
      context,
      splash,
      targetProducts,
      awaitAll: true,
    ).timeout(const Duration(milliseconds: 1200), onTimeout: () {});
    if (!mounted) return;

    // 3) Swap the grid to the now-warm category (instant from the memory cache).
    await categoryProvider.selectKioskCategory('$id');
    if (!mounted) return;

    // 4) Warm neighbours for the next tap.
    KioskMenuImageHelper.precacheAroundSelected(
        context, categoryProvider, splash,
        showImages: context.read<KioskAuthProvider>().showImages,
        includeOptions: true);
  }

  @override
  Widget build(BuildContext context) {
    // Per-kiosk theme (admin > Device > Theme). Null field = the built-in look.
    final KioskTheme theme = context
        .select<KioskAuthProvider, KioskTheme>((a) => a.portraitTheme);
    return Scaffold(
      backgroundColor: theme.screenBg ?? KioskColors.cream,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            // `s` = legacy kiosk scale, still used by the deal banner, empty
            // state and search field internals. `u` = 1 Figma px.
            final double s = KioskLayout.scaleOf(context, constraints);
            final bool landscape =
                KioskLayout.isLandscape(context, constraints);
            final double u = constraints.maxWidth / KioskSpacing.frameWidth;
            final double inset = KioskSpacing.pageInset * u;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _MenuHeader(
                  u: u,
                  search: KioskMenuSearch(
                    s: s,
                    diameter: KioskSpacing.headerButton * u,
                    expandedWidth: KioskSpacing.searchExpandedWidth * u,
                    ringStroke: _kRingStroke * u,
                    iconAsset: _kSearchSvg,
                    iconSize: KioskSpacing.searchIcon * u,
                    open: _searchOpen,
                    controller: _searchCtrl,
                    focusNode: _searchFocus,
                    onOpen: _openSearch,
                    onClose: _closeSearch,
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                        inset, 0, inset, KioskSpacing.barBottom * u),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _CategoryPanel(u: u, onSelect: _onSelectCategory),
                        SizedBox(width: KioskSpacing.columnGap * u),
                        Expanded(
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _FilterPillsRow(
                                      u: u,
                                      selected: _selectedTagPills,
                                      onSelect: (label) => setState(() {
                                        if (!_selectedTagPills
                                            .remove(label)) {
                                          _selectedTagPills.add(label);
                                        }
                                      }),
                                    ),
                                    SizedBox(
                                        height: KioskSpacing.pillsToGrid * u),
                                    Expanded(
                                      child: ValueListenableBuilder<
                                          TextEditingValue>(
                                        valueListenable: _searchCtrl,
                                        builder: (context, value, _) =>
                                            _ProductArea(
                                          s: s,
                                          u: u,
                                          landscape: landscape,
                                          tagFilters: _selectedTagPills,
                                          searchQuery: sanitizeSearchQuery(value.text),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              // Figma "fade": page colour rising over the
                              // grid, solid behind the bottom bar.
                              Positioned(
                                left: 0,
                                right: 0,
                                bottom: 0,
                                child: IgnorePointer(
                                  child: _BottomFade(
                                    u: u,
                                    color: theme.screenBg ?? KioskColors.cream,
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 0,
                                right: 0,
                                bottom: 0,
                                child: _CartBarEntrance(
                                    child: _CartBar(u: u)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Header band (0..372 in Figma): A/CAFÉ wordmark left, search / filter /
/// language circles right, a 6-px black rule under both.
class _MenuHeader extends StatelessWidget {
  final double u;
  final Widget search;
  const _MenuHeader({required this.u, required this.search});

  @override
  Widget build(BuildContext context) {
    final double inset = KioskSpacing.pageInset * u;
    final double gap = KioskSpacing.headerButtonGap * u;
    return SizedBox(
      height: KioskSpacing.bodyTop * u,
      child: Stack(
        children: [
          Positioned(
            left: inset,
            top: KioskSpacing.logoTop * u,
            child: _LogoTrigger(u: u),
          ),
          Positioned(
            right: inset,
            top: KioskSpacing.headerTop * u,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                search,
                SizedBox(width: gap),
                _RingButton(
                  diameter: KioskSpacing.headerButton * u,
                  stroke: _kRingStroke * u,
                  onTap: () => openKioskMenuFilterSheet(context),
                  child: CustomAssetImageWidget(
                    _kFilterSvg,
                    width: KioskSpacing.filterIcon * u,
                    height: KioskSpacing.filterIcon * u,
                  ),
                ),
                SizedBox(width: gap),
                _LanguageFlagButton(u: u),
              ],
            ),
          ),
          Positioned(
            left: inset,
            right: inset,
            top: KioskSpacing.ruleTop * u,
            height: KioskSpacing.ruleHeight * u,
            child: const ColoredBox(color: KioskColors.ink),
          ),
        ],
      ),
    );
  }
}

/// The wordmark doubles as the hidden staff controls the old sidebar footer
/// carried: on a POS till serving as a kiosk it is the triple-tap way back to
/// POS (KioskStaffExitTrigger); everywhere else a tap opens the unchanged
/// logout dropdown + confirmation (KioskLogoutButton).
class _LogoTrigger extends StatelessWidget {
  final double u;
  const _LogoTrigger({required this.u});

  @override
  Widget build(BuildContext context) {
    final Widget logo = CustomAssetImageWidget(
      _kLogoSvg,
      width: KioskSpacing.logoWidth * u,
      height: KioskSpacing.logoHeight * u,
    );
    final bool kioskMode = context.select<KioskAuthProvider, bool>(
        (a) => a.kioskModeActive);
    return kioskMode
        ? KioskStaffExitTrigger(child: logo)
        : KioskLogoutButton(child: logo);
  }
}

/// Clear circle with a black ring drawn outside its [diameter] (Figma draws
/// the header strokes outside the shape).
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
            color: KioskColors.ink,
            width: stroke,
            strokeAlign: BorderSide.strokeAlignOutside,
          ),
        ),
        child: child,
      ),
    );
  }
}

class _LanguageFlagButton extends StatelessWidget {
  final double u;
  const _LanguageFlagButton({required this.u});

  @override
  Widget build(BuildContext context) {
    final String code =
        Provider.of<LocalizationProvider>(context).locale.languageCode;
    final language = AppConstants.languages.firstWhere(
      (l) => l.languageCode == code,
      orElse: () => AppConstants.languages.first,
    );
    final double d = KioskSpacing.flagButton * u;
    return _RingButton(
      diameter: d,
      stroke: _kFlagRingStroke * u,
      onTap: () => openKioskLanguageSheet(context),
      child: ClipOval(
        child: Image.asset(
          language.imageUrl!,
          width: d,
          height: d,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.high,
        ),
      ),
    );
  }
}

/// Filter pills: one row, as in Figma. Flutter's Loew metrics run ~1-2%
/// wider than Figma's, so the row scales down just enough to stay on one
/// line (never a sideways scroll, which once hid "CEROMO"). Same multi-select
/// toggle as before; a lit pill is filled black with white text.
class _FilterPillsRow extends StatelessWidget {
  final double u;
  final Set<String> selected;
  final ValueChanged<String> onSelect;

  const _FilterPillsRow({
    required this.u,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final double gap = KioskSpacing.pillGap * u;
    return Padding(
      // Figma pills start at x=663, 3 px right of the grid's 660.
      padding: EdgeInsets.only(left: KioskSpacing.cardBorder * u),
      child: SizedBox(
        height: KioskSpacing.pillHeight * u,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int i = 0; i < _kFilterPillLabels.length; i++) ...[
                if (i > 0) SizedBox(width: gap),
                _FilterPill(
                  u: u,
                  label: _kFilterPillLabels[i],
                  selected: selected.contains(_kFilterPillLabels[i]),
                  onTap: () => onSelect(_kFilterPillLabels[i]),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  final double u;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _FilterPill({
    required this.u,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return KioskTap(
      onTap: onTap,
      child: Container(
        height: KioskSpacing.pillHeight * u,
        padding: EdgeInsets.only(
          left: KioskSpacing.pillPadLeft * u,
          right: KioskSpacing.pillPadRight * u,
        ),
        decoration: BoxDecoration(
          color: selected ? KioskColors.ink : Colors.transparent,
          borderRadius: BorderRadius.circular(KioskRadius.pill * u),
          border: Border.all(
              color: KioskColors.ink, width: KioskSpacing.pillBorder * u),
        ),
        // widthFactor 1: the pill hugs its label instead of filling the row.
        child: Center(
          widthFactor: 1,
          child:
              Text(label, style: KioskTextStyles.pill(u, selected: selected)),
        ),
      ),
    );
  }
}

/// Left category panel: outlined cream card holding the scrolling category
/// list. Runs from the pills' top to the bottom bar's bottom.
class _CategoryPanel extends StatelessWidget {
  final double u;
  final void Function(int id) onSelect;
  const _CategoryPanel({required this.u, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final KioskTheme theme = context
        .select<KioskAuthProvider, KioskTheme>((a) => a.portraitTheme);
    return Container(
      width: KioskSpacing.panelWidth * u,
      decoration: BoxDecoration(
        color: theme.sidebarBg ?? KioskColors.card,
        borderRadius: BorderRadius.circular(KioskRadius.panel * u),
        border: Border.all(
            color: KioskColors.cardBorder,
            width: KioskSpacing.panelBorder * u),
      ),
      clipBehavior: Clip.antiAlias,
      child: _CategoryRail(u: u, onSelect: onSelect),
    );
  }
}

/// Category list. Each row: the category photo (290 box, contained) with its
/// name under it; the selected row gets a black rounded outline.
///
/// The image follows the per-device "Show Category Images" Kiosk Setting and
/// the picture-less device mode, exactly as before: when either is off, the
/// row shows the label alone (no image fetched).
class _CategoryRail extends StatelessWidget {
  final double u;
  final void Function(int id) onSelect;
  const _CategoryRail({required this.u, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    // watch (not read) so a live device.settings push re-skins the rail.
    final KioskAuthProvider auth = context.watch<KioskAuthProvider>();
    final bool images =
        auth.categoryLayout == PosCategoryLayout.tiles && auth.showImages;
    final String? imageBaseUrl =
        context.read<SplashProvider>().baseUrls?.categoryImageUrl;

    return Consumer<CategoryProvider>(
      builder: (context, category, _) {
        final categories = category.categoryList;
        if (categories == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return ScrollConfiguration(
          behavior: const _NoGlowScrollBehavior(),
          child: ListView.builder(
            padding: EdgeInsets.only(
              top: KioskSpacing.panelPadTop * u,
              bottom: KioskSpacing.panelPadTop * u,
            ),
            itemCount: categories.length,
            itemBuilder: (context, index) {
              final c = categories[index];
              final String image = c.image ?? '';
              return _RailItem(
                u: u,
                name: c.name ?? '',
                imageUrl: images && imageBaseUrl != null && image.isNotEmpty
                    ? '$imageBaseUrl/$image'
                    : null,
                showImage: images,
                selected: '${c.id}' == category.selectedSubCategoryId,
                onTap: () => onSelect(c.id!),
              );
            },
          ),
        );
      },
    );
  }
}

class _RailItem extends StatelessWidget {
  final double u;
  final String name;
  final String? imageUrl;
  final bool showImage;
  final bool selected;
  final VoidCallback onTap;
  const _RailItem({
    required this.u,
    required this.name,
    required this.imageUrl,
    required this.showImage,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final KioskTheme theme = context
        .select<KioskAuthProvider, KioskTheme>((a) => a.portraitTheme);
    final Color ink = theme.sidebarText ?? KioskColors.ink;
    final TextStyle style = KioskTextStyles.railLabel(u).copyWith(
      color: ink,
      fontWeight: theme.sidebarBold == false ? FontWeight.w500 : null,
    );
    final double photo = KioskSpacing.railPhoto * u;
    final label = SizedBox(
      width: KioskSpacing.railLabelWidth * u,
      child: Text(
        name.toUpperCase(),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: style,
      ),
    );

    return KioskTap(
      onTap: onTap,
      child: SizedBox(
        height: (showImage
                ? KioskSpacing.railItemHeight
                : KioskSpacing.railItemTextOnlyHeight) *
            u,
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            if (selected)
              Positioned(
                left: KioskSpacing.railActiveInsetH * u,
                right: KioskSpacing.railActiveInsetH * u,
                top: KioskSpacing.railActiveInsetV * u,
                bottom: KioskSpacing.railActiveInsetV * u,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius:
                        BorderRadius.circular(KioskRadius.railActive * u),
                    border: Border.all(
                        color: ink, width: KioskSpacing.railActiveBorder * u),
                  ),
                ),
              ),
            if (showImage) ...[
              Positioned(
                top: KioskSpacing.railPhotoTop * u,
                width: photo,
                height: photo,
                child: imageUrl == null
                    ? const SizedBox.shrink()
                    : CustomImageWidget(
                        image: imageUrl!,
                        placeholder: Images.placeholderImage,
                        emptyWhenMissing: true,
                        fit: BoxFit.contain,
                      ),
              ),
              Positioned(top: KioskSpacing.railLabelTop * u, child: label),
            ] else
              Positioned.fill(child: Center(child: label)),
          ],
        ),
      ),
    );
  }
}

/// Figma "fade" (top 3870, 660 tall): clear -> page colour at 38%, solid to
/// the frame bottom. Here: the 301 px above the bar, then solid behind it.
class _BottomFade extends StatelessWidget {
  final double u;
  final Color color;
  const _BottomFade({required this.u, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: KioskSpacing.barFadeHeight * u,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [color.withValues(alpha: 0), color, color],
              stops: const [0, KioskSpacing.barFadeSolidStop, 1],
            ),
          ),
        ),
        Container(height: KioskSpacing.barHeight * u, color: color),
      ],
    );
  }
}

/// Right product area: responsive product grid with a static "SPECIAL EDITION"
/// promo banner inserted after the first rows.
class _ProductArea extends StatelessWidget {
  final double s;
  final double u;
  final bool landscape;
  final Set<String> tagFilters;
  final String searchQuery;
  const _ProductArea({
    required this.s,
    required this.u,
    this.landscape = false,
    this.tagFilters = const <String>{},
    this.searchQuery = '',
  });

  @override
  Widget build(BuildContext context) {
    // The allergen answer is session state rather than a provider, so the grid
    // subscribes to it directly — the customer is looking straight at this grid
    // when the popup closes over it, and the excluded products have to be gone
    // by the time they see it again.
    return ListenableBuilder(
      listenable: KioskAllergenPreferences.instance,
      builder: (context, _) => Consumer2<CategoryProvider, SearchProvider>(
        builder: (context, category, search, _) {
          final bool searching = searchQuery.isNotEmpty;
          final bool filtersActive =
              searching || kioskMenuFiltersActive(category, search);
          List<Product> products = searching
              // Search spans the whole menu, then the sheet's sort/price apply.
              ? filterKioskProducts(
                  products: searchKioskProducts(
                      category.allPrefetchedProducts, searchQuery),
                  searchProvider: search,
                )
              : filtersActive
                  ? applyKioskMenuFilters(
                      categoryProvider: category,
                      searchProvider: search,
                    )
                  : (category.categoryProductModel?.products ?? const []);
          products = filterKioskProductsByTag(
            products: products,
            pillLabels: tagFilters,
          );
          // Applied on BOTH branches above, unlike the search-sheet filters:
          // an allergen is a constraint, not a preference, so it must hold even
          // when the customer never opened the filter sheet.
          products = filterKioskProductsByAllergens(
            products: products,
            avoided: KioskAllergenPreferences.instance.avoided,
          );

          return category.categoryProductModel == null && !filtersActive
              ? _ProductGridSkeleton(u: u)
              : products.isEmpty
                  ? _EmptyProductArea(s: s, searchQuery: searchQuery)
                  : _ProductGrid(
                      s: s,
                      u: u,
                      products: products,
                      // Per-category override only when a single category is on
                      // screen. With search/tag filters active the grid spans
                      // categories, so there is no one category to key on --
                      // keep the responsive count.
                      columnsOverride: filtersActive
                          ? null
                          : context
                              .read<KioskAuthProvider>()
                              .columnsForCategory(category.selectedCategoryId),
                    );
        },
      ),
    );
  }
}

/// What the customer sees when the category has nothing to show.
///
/// Split out because the allergen case needs a way BACK. Once the popup has
/// been answered it never reopens on its own, so a customer who ticked
/// something by mistake would otherwise be left staring at an empty menu for
/// the rest of the order with no way to undo it — and the one thing they
/// cannot do is notice which products are missing.
class _EmptyProductArea extends StatelessWidget {
  final double s;
  final String searchQuery;
  const _EmptyProductArea({required this.s, this.searchQuery = ''});

  @override
  Widget build(BuildContext context) {
    final bool byAllergen = KioskAllergenPreferences.instance.hasSelection;

    if (searchQuery.isNotEmpty && !byAllergen) {
      return SearchEmptyState(
        message:
            '${kioskTranslate(context, 'no_search_results', 'No products found for')} \u201C${echoSearchTerm(searchQuery)}\u201D',
        style: rubikRegular.copyWith(
            fontSize: 44 * s,
            letterSpacing: 0,
            color: Theme.of(context).hintColor),
        iconSize: 140 * s,
        gap: 32 * s,
        padding: 32 * s,
      );
    }

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            byAllergen
                    // "No items" reads as a broken menu. Name the cause.
                    ? kioskTranslate(context, 'allergen_no_matching_items',
                        'No items match your allergen filters')
                    : (getTranslated('no_items', context) ?? 'No items'),
            textAlign: TextAlign.center,
            style: rubikRegular.copyWith(
                fontSize: 32 * s, color: Theme.of(context).hintColor),
          ),
          if (byAllergen) ...[
            SizedBox(height: 32 * s),
            KioskTap(
              onTap: () => showKioskAllergenFilter(context),
              child: Padding(
                padding:
                    EdgeInsets.symmetric(horizontal: 32 * s, vertical: 16 * s),
                child: Text(
                  kioskTranslate(context, 'allergen_change_filters',
                      'Change allergen filters'),
                  textAlign: TextAlign.center,
                  style: rubikRegular.copyWith(
                    fontSize: 32 * s,
                    color: Colors.black,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Menu grid geometry: the device's per-category column count (see
/// [_MenuGridGeometry.resolve]); the 912x1040 Figma card is scaled to the
/// column width, so 2 and 3 per row are the same design at different sizes.
class _MenuGridGeometry {
  final int columns;
  final double gap;
  final double tileWidth;
  final double tileHeight;
  final EdgeInsets padding;

  const _MenuGridGeometry._(
      this.columns, this.gap, this.tileWidth, this.tileHeight, this.padding);

  factory _MenuGridGeometry.resolve({
    required double areaWidth,
    required double u,
    required bool showImages,
    int? columnsOverride,
  }) {
    final double gap = KioskSpacing.gridGap * u;
    // Bottom room so the last row can scroll clear of the bar and half the fade.
    final EdgeInsets padding = EdgeInsets.only(
        bottom: (KioskSpacing.barHeight + KioskSpacing.barFadeHeight / 2) * u);
    // Column count = the pre-redesign logic, unchanged: the admin's
    // per-device, per-category "Products Per Row" override when one is stored,
    // else the responsive count (min 3). The admin form treats 3 as "automatic"
    // and the backend never stores it (Device::sanitizeCategoryColumns drops
    // it), so a category set to 3 arrives here as NO override -- the fallback
    // must stay the responsive count, never a hardcoded 2.
    final int columns = KioskProductGridGeometry.resolve(
      areaWidth: areaWidth,
      gap: gap,
      showImages: showImages,
      columnsOverride: columnsOverride,
    ).columns;
    final double tileWidth = (areaWidth - gap * (columns - 1)) / columns;
    final double tileHeight = showImages
        ? tileWidth * (KioskSpacing.cardHeight / KioskSpacing.cardWidth)
        : tileWidth * 0.34;
    return _MenuGridGeometry._(columns, gap, tileWidth, tileHeight, padding);
  }

  SliverGridDelegate get delegate => SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        crossAxisSpacing: gap,
        mainAxisSpacing: gap,
        mainAxisExtent: tileHeight,
      );
}

class _ProductGrid extends StatelessWidget {
  final double s;
  final double u;
  final List<Product> products;

  /// Per-device, per-category products-per-row override for the category being
  /// shown. Null = no override, so the grid keeps its responsive column count.
  final int? columnsOverride;
  const _ProductGrid({
    required this.s,
    required this.u,
    required this.products,
    this.columnsOverride,
  });

  @override
  Widget build(BuildContext context) {
    final bool showImages = context.watch<KioskAuthProvider>().showImages;
    return LayoutBuilder(
      builder: (context, constraints) {
        final geo = _MenuGridGeometry.resolve(
          areaWidth: constraints.maxWidth,
          u: u,
          showImages: showImages,
          columnsOverride: columnsOverride,
        );
        final int columns = geo.columns;

        // Split so the full-width promo banner sits after the first two rows.
        final int firstCount =
            products.length >= columns * 2 ? columns * 2 : products.length;
        final List<Product> remaining = products.sublist(firstCount);

        Widget card(Product p) => KioskProductCard(
              s: s,
              tileWidth: geo.tileWidth,
              product: p,
              badge: kioskCardBadgeFor(p),
              showImages: showImages,
              menuStyle: true,
            );

        // Rows, not a fixed-extent grid: each row is as tall as its tallest
        // card, and a short last row keeps its column width, left aligned.
        Widget cardRows(List<Product> list) {
          final int rowCount = (list.length + columns - 1) ~/ columns;
          return SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, r) {
                final int start = r * columns;
                final int end = (start + columns).clamp(0, list.length);
                return Padding(
                  padding: EdgeInsets.only(top: r == 0 ? 0 : geo.gap),
                  child: PosEqualHeightRow(
                    columns: columns,
                    spacing: geo.gap,
                    children: [
                      for (final p in list.sublist(start, end)) card(p),
                    ],
                  ),
                );
              },
              childCount: rowCount,
            ),
          );
        }

        return ScrollConfiguration(
          behavior: const _NoGlowScrollBehavior(),
          child: Consumer<KioskDealProvider>(
            builder: (context, dealsProvider, _) {
              // Isolate deal UI: a banner failure must never blank the product grid.
              List<KioskDeal> deals = const <KioskDeal>[];
              try {
                deals = dealsProvider.deals;
              } catch (_) {
                deals = const <KioskDeal>[];
              }
              // Picture-less device: the promo rail is pure deal artwork with
              // no text-only form, so it is dropped entirely rather than shown
              // as a blank/gradient box.
              final bool showPromo = deals.isNotEmpty && showImages;
              final int splitAt = showPromo ? firstCount : products.length;
              final List<Product> rest =
                  showPromo ? remaining : const <Product>[];

              return CustomScrollView(
                slivers: [
                  cardRows(products.sublist(0, splitAt)),
                  if (showPromo)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.only(
                          top: geo.gap,
                          bottom: rest.isNotEmpty ? geo.gap : 0,
                        ),
                        // Figma "image 44": full-width, 35 radius. The deal
                        // artwork keeps its own aspect (see
                        // KioskDealBannerGeometry) so it is never cropped.
                        child: ClipRRect(
                          borderRadius:
                              BorderRadius.circular(KioskRadius.banner * u),
                          child: KioskDealPromoBanner(s: s, deals: deals),
                        ),
                      ),
                    ),
                  if (rest.isNotEmpty) cardRows(rest),
                  SliverToBoxAdapter(
                      child: SizedBox(height: geo.padding.bottom)),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

/// Loading skeleton for the product grid: shimmering cards laid out with the
/// exact same geometry as [_ProductGrid], so the switch from skeleton to real
/// products is a seamless in-place swap (no size jump).
class _ProductGridSkeleton extends StatelessWidget {
  final double u;
  const _ProductGridSkeleton({required this.u});

  @override
  Widget build(BuildContext context) {
    final bool showImages = context.watch<KioskAuthProvider>().showImages;
    return LayoutBuilder(
      builder: (context, constraints) {
        final geo = _MenuGridGeometry.resolve(
          areaWidth: constraints.maxWidth,
          u: u,
          showImages: showImages,
        );
        return IgnorePointer(
          child: GridView.builder(
            physics: const NeverScrollableScrollPhysics(),
            padding: geo.padding,
            itemCount: geo.columns * 2,
            gridDelegate: geo.delegate,
            itemBuilder: (context, index) =>
                _SkeletonCard(tileWidth: geo.tileWidth, showImages: showImages),
          ),
        );
      },
    );
  }
}

class _SkeletonCard extends StatelessWidget {
  final double tileWidth;
  final bool showImages;
  const _SkeletonCard({required this.tileWidth, this.showImages = true});

  @override
  Widget build(BuildContext context) {
    final double cu = tileWidth / KioskSpacing.cardWidth;
    return Container(
      decoration: BoxDecoration(
        color: KioskColors.card,
        borderRadius: BorderRadius.circular(KioskRadius.card * cu),
        border: Border.all(
            color: KioskColors.cardBorder, width: KioskSpacing.cardBorder * cu),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment:
            showImages ? MainAxisAlignment.start : MainAxisAlignment.center,
        children: [
          if (showImages) ...[
            Padding(
              padding: EdgeInsets.all(KioskSpacing.dividerInset * cu),
              child: SizedBox(
                height: (KioskSpacing.dividerTop -
                        KioskSpacing.dividerInset * 2) *
                    cu,
                child: CustomImageWidget.shimmerBox(),
              ),
            ),
            Container(
                height: KioskSpacing.dividerHeight * cu,
                margin: EdgeInsets.symmetric(
                    horizontal: KioskSpacing.dividerInset * cu),
                color: KioskColors.cardDivider),
            SizedBox(
                height: (KioskSpacing.nameTop -
                        KioskSpacing.dividerTop -
                        KioskSpacing.dividerHeight) *
                    cu),
          ],
          Center(
            child: CustomImageWidget.shimmerBox(
                width: 540 * cu, height: KioskSpacing.nameHeight * cu),
          ),
          SizedBox(height: KioskSpacing.nameInset * cu),
          Center(
            child: CustomImageWidget.shimmerBox(
                width: 240 * cu, height: KioskSpacing.priceHeight * cu),
          ),
        ],
      ),
    );
  }
}

/// Slides the cart bar in from the left (left -> right) when the menu is shown,
/// and again each time the menu is returned to from a screen pushed over it
/// (the product options screen). Wrapper only: the bar itself and the menu
/// layout are unchanged.
class _CartBarEntrance extends StatefulWidget {
  final Widget child;
  const _CartBarEntrance({required this.child});

  @override
  State<_CartBarEntrance> createState() => _CartBarEntranceState();
}

class _CartBarEntranceState extends State<_CartBarEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  );
  late final Animation<Offset> _offset =
      Tween<Offset>(begin: const Offset(-1, 0), end: Offset.zero)
          .chain(CurveTween(curve: Curves.easeInOut))
          .animate(_controller);

  Animation<double>? _covered;
  bool _wasCovered = false;

  @override
  void initState() {
    super.initState();
    _controller.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final Animation<double>? secondary =
        ModalRoute.of(context)?.secondaryAnimation;
    if (!identical(secondary, _covered)) {
      _covered?.removeStatusListener(_onCovered);
      _covered = secondary;
      secondary?.addStatusListener(_onCovered);
    }
  }

  /// `secondaryAnimation` runs while another route is pushed over this one and
  /// settles back to dismissed when it is popped: that is "returned to".
  void _onCovered(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _wasCovered = true;
    } else if (status == AnimationStatus.dismissed && _wasCovered) {
      _wasCovered = false;
      if (mounted) _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _covered?.removeStatusListener(_onCovered);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ClipRect(child: SlideTransition(position: _offset, child: widget.child));
}

/// Bottom bar (Figma btn-combo + btn-view-cart, 320 tall, 28 apart).
///  • empty  → VIEW CART with the total, full width.
///  • filled → the latest item on the left (Figma combo-card layout, "+" adds
///    another) and VIEW CART with the total and item count on the right.
/// Check-out stays on the cart screen, one tap away.
class _CartBar extends StatelessWidget {
  final double u;
  const _CartBar({required this.u});

  @override
  Widget build(BuildContext context) {
    // The coupon is read here too: this bar quotes the customer the same
    // number the cart screen and the payment screen will, and summing the
    // lines on their own would quietly drop tax and any applied coupon.
    return Consumer2<CartProvider, CouponProvider>(
      builder: (context, cartProvider, couponProvider, _) {
        final cartList = cartProvider.cartList;
        final double total =
            kioskPayableTotal(cartList, couponProvider.discount ?? 0);
        final int count = kioskCartItemCount(cartList);
        final Widget viewCart = _ViewCartButton(u: u, total: total, count: count);

        return SizedBox(
          height: KioskSpacing.barHeight * u,
          child: count == 0
              ? viewCart
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _LatestItemCard(
                        u: u,
                        cart: cartList.isNotEmpty ? cartList.last : null,
                        index: cartList.length - 1,
                      ),
                    ),
                    SizedBox(width: KioskSpacing.cartGap * u),
                    Expanded(child: viewCart),
                  ],
                ),
        );
      },
    );
  }
}

class _ViewCartButton extends StatelessWidget {
  final double u;
  final double total;
  final int count;
  const _ViewCartButton(
      {required this.u, required this.total, required this.count});

  @override
  Widget build(BuildContext context) {
    final double badge = KioskSpacing.cartCount * u;
    final String label =
        (getTranslated('view_cart', context) ?? 'VIEW CART').toUpperCase();
    return Material(
      color: KioskColors.ink,
      borderRadius: BorderRadius.circular(KioskRadius.bar * u),
      clipBehavior: Clip.antiAlias,
      child: KioskTap(
        onTap: () => openKioskCart(context),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$label ${PriceConverterHelper.convertPrice(total)}',
                  style: KioskTextStyles.viewCart(u),
                ),
                if (count > 0) ...[
                  SizedBox(width: KioskSpacing.cartGap * u),
                  Container(
                    width: badge,
                    height: badge,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                        color: KioskColors.onInk, shape: BoxShape.circle),
                    child: Text('$count',
                        style: KioskTextStyles.cartCount(u)),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The most recently added cart item, laid out like the Figma combo card:
/// photo left, name (Scotch, right-aligned) top right, price + "+" bottom
/// right. Tap opens the cart; "+" adds another of the same item.
class _LatestItemCard extends StatelessWidget {
  final double u;
  final CartModel? cart;
  final int index;
  const _LatestItemCard(
      {required this.u, required this.cart, required this.index});

  @override
  Widget build(BuildContext context) {
    final splash = Provider.of<SplashProvider>(context, listen: false);
    final bool showImages = context.watch<KioskAuthProvider>().showImages;
    final product = cart?.product;
    final bool isDeal = cart?.isDeal == true;
    final String image = isDeal
        ? KioskProductImageHelper.cartLineImageUrl(
            cart: cart!,
            productImageBaseUrl: splash.baseUrls?.productImageUrl,
            dealImageBaseUrl: splash.baseUrls?.dealImageUrl,
          )
        : '${splash.baseUrls?.productImageUrl}/${product?.image}';
    // `cart` is a public field, so the `== null` check above does not promote
    // it (dart.dev/go/non-promo-public-field). The bang is safe on this branch.
    // Per-unit price (product + add-ons), not lineTotal/qty — that old split
    // shrank when qty rose because add-ons were not scaled with quantity.
    final double unitPrice = cart == null ? 0 : kioskLineUnitPrice(cart!);
    final String title = isDeal
        ? (cart?.dealTitle ?? product?.name ?? '')
        : (product?.name ?? '');
    final double plus = KioskSpacing.comboPlus * u;
    // Title column: from the end of the photo column to the right inset.
    final double photoRight =
        (KioskSpacing.comboPhotoLeft + KioskSpacing.comboPhotoWidth) * u;

    return Material(
      color: KioskColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(KioskRadius.bar * u),
        side: BorderSide(
            color: KioskColors.comboBorder,
            width: KioskSpacing.comboBorder * u),
      ),
      clipBehavior: Clip.antiAlias,
      child: KioskTap(
        onTap: () => openKioskCart(context),
        child: Stack(
          children: [
            // Photo. Dropped on a picture-less device.
            if (showImages)
              Positioned(
                left: KioskSpacing.comboPadLeft * u,
                top: KioskSpacing.comboTitleTop * u,
                bottom: KioskSpacing.comboTitleTop * u,
                right: (KioskSpacing.cardWidth - photoRight / u) * u,
                child: KioskTrimmedImage(image: image),
              ),
            Positioned(
              top: KioskSpacing.comboTitleTop * u,
              right: KioskSpacing.comboTitleRight * u,
              left: showImages ? photoRight : KioskSpacing.comboPadLeft * u,
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: KioskTextStyles.comboTitle(u),
              ),
            ),
            Positioned(
              top: KioskSpacing.comboPriceTop * u,
              right: KioskSpacing.comboPriceRight * u,
              child: Text(
                PriceConverterHelper.convertPrice(unitPrice),
                style: KioskTextStyles.comboPrice(u),
              ),
            ),
            Positioned(
              top: KioskSpacing.comboPlusTop * u,
              right: KioskSpacing.comboPlusRight * u,
              child: Material(
                color: KioskColors.ink,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: KioskTap(
                  onTap: product == null
                      ? null
                      : () => Provider.of<CartProvider>(context, listen: false)
                          .onUpdateCartQuantity(
                              index: index, product: product, isRemove: false),
                  child: SizedBox(
                    width: plus,
                    height: plus,
                    child: Center(
                      child: Text('+', style: KioskTextStyles.comboPlus(u)),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
