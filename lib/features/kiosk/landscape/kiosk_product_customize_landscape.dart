part of '../screens/kiosk_product_customize_sheet.dart';

// =============================================================================
// KIOSK PRODUCT CUSTOMIZE — LANDSCAPE SHEET
// =============================================================================
// Figma `egyp8Y2o5BtoJLo8SrcWrX`, section 2780:1162 "B2. PRODUCT STEPS (V5)":
// 2780:1165 milk, 1434 / 1698 / 1962 extras (text, photo, "+N MORE"), 2234 cup
// or can, 2494 size, 2741 toppings.
//
// A sheet over the dimmed menu. The close button, the step bar, the product
// column and the footer stay still; only the question and its options slide.
// One option group is one step.
//
// The option tiles, step bar and close button are the portrait sheet's
// components at a smaller size in Figma too, so this file mounts those widgets
// with its own unit ([_LandscapeCustomizeSpec.tile], `.chrome`) and never
// changes them. Everything else is a `_Landscape*` widget below.
//
// Every number is a px on the 1366x1024 canvas times one scale
// ([LandscapeMetrics]). On a wider window the canvas is centred; on a taller
// one the extra height goes between the options and the footer.
// =============================================================================

class _LandscapeCustomizeSpec {
  _LandscapeCustomizeSpec._();

  static const Duration slide = Duration(milliseconds: 280);

  // Portrait component px -> landscape px.
  static const double tile = 0.3563; // 772x330 -> 275.064x117.579
  static const double chrome = 0.4; // 132 circles -> 52.8
  static const double choice = 0.39; // 168 thumb -> 65.52

  // Sheet.
  static const double sheetTop = 80;
  static const double sheetRadius = 40;
  static const double inset = 40;
  static const double chromeTop = 28;

  // Product column. All y values are from the sheet's top edge.
  static const double columnWidth = 400;
  static const double infoTop = 358;
  static const double infoTopWide = 399;
  static const double infoTopNoPhoto = 100;
  static const double infoHeight = 187; // 358 -> choices at 545
  static const double infoHeightWide = 152; // 399 -> choices at 551
  static const double nameSize = 27;
  static const double nameSizeWide = 24;
  static const double descriptionSize = 20;
  static const double priceSize = 27.2;
  static const double badge = 28;
  static const double badgeGlyph = 16;
  static const double badgeGap = 6;

  // Where the VISIBLE photo sits in the frames (the transparent canvas margin
  // is trimmed): a glass, and a wide tray.
  static const Rect photo = Rect.fromLTWH(111, 117, 204, 191);
  static const Rect photoWide = Rect.fromLTWH(54, 138, 373, 229);

  // Chosen squares: 4 per row, 2 rows, the 8th becomes "+N MORE".
  static const double choicesLeft = 32;
  static const double choicePitchX = 100;
  static const double choicePitchY = 122;
  static const int choiceColumns = 4;
  static const int choicesMaxVisible = 8;

  // Question + options.
  static const double bodyLeft = 480;
  static const double bodyTop = 100;
  static const double gridTop = 176;
  static const double gridWidth = 845.856;

  /// Room round the grid inside its clip, for the count badge (6.4 above and
  /// 4.3 right of a tile) and the outline.
  static const double gridBleed = 10;
  static const double gridToFooter = 20;

  // Cup / can.
  static const double vesselWidth = 417.584;
  static const double vesselHeight = 306.418;
  static const double vesselPhotoWidth = 178.148;
  static const double vesselPhotoHeight = 213.78;
  static const double cupWidth = 138.957;
  static const double cupHeight = 189.195;
  static const double vesselLabelGap = 17.102;
  static const double vesselLabel = 19.953;

  // Footer.
  static const double footerHeight = 96;
  static const double buttonHeight = 76;
  static const double buttonGap = 12;
  static const double buttonRadius = 15.933;
  static const double buttonFont = 22;
}

/// Opens the landscape sheet over the menu: portrait's bottom-to-top entry,
/// with the landscape frames' 50% scrim.
class _LandscapeCustomizeRoute<T> extends _KioskCustomizeRoute<T> {
  _LandscapeCustomizeRoute({required super.builder});

  @override
  Color? get barrierColor => LandscapePopupSpec.scrim;
}

/// Landscape product customize flow. Same product, same [ProductProvider]
/// picks, same validation and cart write as portrait (see
/// [_KioskCustomizeActions]); only the presentation differs.
class KioskProductCustomizeLandscapeScreen extends StatefulWidget {
  final Product product;
  final int? cartIndex;
  final String? initialInstruction;
  final ValueChanged<CartModel>? onConfigured;

  const KioskProductCustomizeLandscapeScreen({
    super.key,
    required this.product,
    this.cartIndex,
    this.initialInstruction,
    this.onConfigured,
  });

  @override
  State<KioskProductCustomizeLandscapeScreen> createState() =>
      _KioskProductCustomizeLandscapeScreenState();
}

class _KioskProductCustomizeLandscapeScreenState
    extends State<KioskProductCustomizeLandscapeScreen>
    with
        _KioskCustomizeActions<KioskProductCustomizeLandscapeScreen>,
        SingleTickerProviderStateMixin {
  String? _instruction;
  late final KioskCustomizeSections _sections;

  /// One page per option group, in the same order as portrait.
  late final List<_StepPage> _pages;
  int _page = 0;

  /// Furthest page reached: the step bar lets the customer return to these.
  int _furthest = 0;

  /// The page sliding out, null when nothing moves.
  int? _leaving;
  late final AnimationController _slide = AnimationController(
    vsync: this,
    duration: _LandscapeCustomizeSpec.slide,
  )..addStatusListener((status) {
      if (status == AnimationStatus.completed && _leaving != null) {
        setState(() => _leaving = null);
      }
    });

  bool get _sliding => _leaving != null;

  @override
  Product get product => widget.product;
  @override
  int? get cartIndex => widget.cartIndex;
  @override
  String? get instruction => _instruction;
  @override
  ValueChanged<CartModel>? get onConfigured => widget.onConfigured;

  @override
  void initState() {
    super.initState();
    final String initial = widget.initialInstruction?.trim() ?? '';
    _instruction = initial.isEmpty ? null : initial;

    _sections = KioskCustomizeSections.of(product);
    _pages = [
      if (_sections.size.isNotEmpty)
        _StepPage(_CustomizeStep.milks,
            variations: _sections.size, isSize: true),
      for (final e in _sections.dietary)
        _StepPage(_CustomizeStep.milks, variations: [e]),
      for (final g in product.effectiveAddOnGroups)
        _StepPage(_CustomizeStep.addOns, addOnGroup: g),
      for (final e in _sections.cupCan)
        _StepPage(_CustomizeStep.cupOrCan, variations: [e]),
    ];

    // A product with nothing to ask falls back to Version A in [build], which
    // emits its own started/abandoned pair.
    if (_pages.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      track(context, KioskCustomizeEvent.customizationStarted);
      precacheSuccessAnimation(context);
      track(context, KioskCustomizeEvent.stepViewed,
          step: _pages.first.step.analyticsName);
    });
  }

  @override
  void dispose() {
    final bool suppress = KioskCustomizeExperienceHost.suppressAbandonOnce;
    if (suppress) {
      KioskCustomizeExperienceHost.suppressAbandonOnce = false;
    }
    if (!_completed && !suppress && _pages.isNotEmpty) {
      KioskCustomizeAnalytics.instance.track(
        KioskCustomizeEvent.customizationAbandoned,
        experience: _lastExperience,
        productId: product.id,
        step: _pages[_page].step.analyticsName,
      );
    }
    unawaited(KioskCustomizeAnalytics.instance.flush());
    _slide.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Steps
  // ---------------------------------------------------------------------------

  bool _isPageSatisfied(
    BuildContext context,
    ProductProvider productProvider,
    _StepPage page, {
    bool silent = true,
  }) {
    if (page.addOnGroup != null) {
      return _validateAddOnGroups(context, productProvider,
          silent: silent, only: [page.addOnGroup!]);
    }
    return _validateVariations(
        context, productProvider, page.variations.map((e) => e.key),
        silent: silent);
  }

  /// The only place the page changes, so every way of getting there (NEXT,
  /// PREVIOUS, the step bar, a chosen square, the pop-up) slides the right
  /// way. Ignored while a slide is running: a double tap cannot skip a step.
  void _goToPage(int index) {
    if (_sliding || index == _page || index < 0 || index >= _pages.length) {
      return;
    }
    final _CustomizeStep from = _pages[_page].step;
    final _CustomizeStep to = _pages[index].step;
    setState(() {
      _leaving = _page;
      _page = index;
      _furthest = math.max(_furthest, index);
    });
    _slide.forward(from: 0);
    if (from != to) {
      track(context, KioskCustomizeEvent.stepViewed, step: to.analyticsName);
    }
  }

  void _next(BuildContext context, ProductProvider productProvider) {
    if (_sliding ||
        _page + 1 >= _pages.length ||
        !_isPageSatisfied(context, productProvider, _pages[_page],
            silent: false)) {
      return;
    }
    final _CustomizeStep from = _pages[_page].step;
    if (from != _pages[_page + 1].step) {
      track(context, KioskCustomizeEvent.stepCompleted,
          step: from.analyticsName);
    }
    _goToPage(_page + 1);
  }

  /// One step back; on the first step it leaves the product.
  void _previous(BuildContext context) {
    if (_sliding) return;
    _page > 0 ? _goToPage(_page - 1) : _close(context);
  }

  void _close(BuildContext context) => KioskDiscardGuard.close(
        context,
        () => KioskNavigationHelper.popOrNavigate(context,
            fallback: RouterHelper.getKioskMenuRoute),
      );

  void _showChoices(BuildContext context, double s) => showLandscapePopup<void>(
        context,
        label: kioskTranslate(context, 'your_choices', 'Your choices'),
        builder: (popupContext) => _LandscapeChoicesPopup(
          s: s,
          product: product,
          pages: _pages,
          onClose: () => Navigator.of(popupContext).pop(),
          onEditPage: (index) {
            Navigator.of(popupContext).pop();
            if (mounted) _goToPage(index);
          },
        ),
      );

  // ---------------------------------------------------------------------------
  // Layout
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    if (_pages.isEmpty) {
      return KioskProductCustomizeScreen(
        product: product,
        cartIndex: cartIndex,
        initialInstruction: _instruction,
        onConfigured: onConfigured,
      );
    }

    final KioskCustomizeTheme theme = _customizeTheme(context);
    return Material(
      type: MaterialType.transparency,
      child: LandscapeScaled(
        child: Consumer<ProductProvider>(
          builder: (context, productProvider, _) {
            _lastExperience = experienceOf(context);
            return _buildSheet(
                context, LandscapeMetrics.of(context), productProvider, theme);
          },
        ),
      ),
    );
  }

  Widget _buildSheet(BuildContext context, LandscapeMetrics m,
      ProductProvider pp, KioskCustomizeTheme theme) {
    final double s = m.scale;
    final double side =
        math.max(0, (m.size.width - LandscapeMetrics.designWidth * s) / 2);
    final double safeBottom = MediaQuery.paddingOf(context).bottom;
    final double footer = _LandscapeCustomizeSpec.footerHeight * s + safeBottom;
    final double bodyLeft = side +
        (_LandscapeCustomizeSpec.bodyLeft - _LandscapeCustomizeSpec.gridBleed) *
            s;
    const double chromeSide = _LandscapeCustomizeSpec.inset + 52.8 + 16;

    return Padding(
      padding: EdgeInsets.only(
          top: math.max(_LandscapeCustomizeSpec.sheetTop * s,
              MediaQuery.paddingOf(context).top)),
      child: Container(
        key: const ValueKey('landscape-customize-sheet'),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: theme.screenBg ?? KioskColors.cream,
          borderRadius: BorderRadius.vertical(
              top: Radius.circular(_LandscapeCustomizeSpec.sheetRadius * s)),
        ),
        child: Stack(
          children: [
            // ---- The only part that slides. ----
            Positioned(
              left: bodyLeft,
              right: 0,
              top: _LandscapeCustomizeSpec.bodyTop * s,
              bottom: footer,
              child: _slidingBody(context, s, pp, theme),
            ),
            // ---- Everything else stays still. ----
            Positioned(
              left: side,
              width: bodyLeft - side,
              top: 0,
              bottom: footer,
              child: _LandscapeProductColumn(
                s: s,
                theme: theme,
                product: product,
                choices: _LandscapeChosenSquares(
                  s: s,
                  theme: theme,
                  pages: _pages,
                  product: product,
                  productProvider: pp,
                  onPageTap: _goToPage,
                  onMore: () => _showChoices(context, s),
                ),
              ),
            ),
            Positioned(
              left: side + chromeSide * s,
              right: side + chromeSide * s,
              top: _LandscapeCustomizeSpec.chromeTop * s,
              // A product with many groups shrinks the bar, never clips it.
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: _SheetStepBar(
                    theme: theme,
                    u: _LandscapeCustomizeSpec.chrome * s,
                    count: _pages.length,
                    current: _page,
                    furthest: _furthest,
                    onTap: _goToPage,
                  ),
                ),
              ),
            ),
            Positioned(
              left: side + _LandscapeCustomizeSpec.inset * s,
              top: _LandscapeCustomizeSpec.chromeTop * s,
              child: KeyedSubtree(
                key: const ValueKey('landscape-customize-close'),
                child: _SheetCloseButton(
                  theme: theme,
                  u: _LandscapeCustomizeSpec.chrome * s,
                  onTap: () => _close(context),
                ),
              ),
            ),
            Positioned(
              left: side + _LandscapeCustomizeSpec.inset * s,
              right: side + _LandscapeCustomizeSpec.inset * s,
              bottom: 0,
              height: footer,
              child: _LandscapeCustomizeFooter(
                s: s,
                theme: theme,
                product: product,
                isLastStep: _page == _pages.length - 1,
                canAdvance: _isPageSatisfied(context, pp, _pages[_page]),
                onPrevious: () => _previous(context),
                onNext: () => _next(context, pp),
                // The last step's button sits where NEXT was: a double tap on
                // NEXT must not add the product.
                onAdd: () {
                  if (!_sliding) _addToCart(context, pp);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Right to left going forward, left to right going back.
  Widget _slidingBody(BuildContext context, double s, ProductProvider pp,
      KioskCustomizeTheme theme) {
    final int? leaving = _leaving;
    final double direction = leaving == null || _page > leaving ? 1 : -1;
    final Animation<double> t =
        _slide.drive(CurveTween(curve: Curves.easeInOut));

    Widget page(int index, {required double from, required double to}) =>
        Positioned.fill(
          key: ValueKey<String>('landscape-step-$index'),
          child: SlideTransition(
            position: _sliding
                ? t.drive(
                    Tween<Offset>(begin: Offset(from, 0), end: Offset(to, 0)))
                : const AlwaysStoppedAnimation<Offset>(Offset.zero),
            child: _LandscapeStepBody(
              s: s,
              theme: theme,
              product: product,
              page: _pages[index],
              productProvider: pp,
            ),
          ),
        );

    return ClipRect(
      child: IgnorePointer(
        ignoring: _sliding,
        child: Stack(
          children: [
            if (leaving != null) page(leaving, from: 0, to: -direction),
            page(_page, from: direction, to: 0),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Product column
// ---------------------------------------------------------------------------

/// Photo, name with allergen discs, description, price, then [choices]. A
/// photo that is wider than tall (a tray of poffertjes) uses the food frames'
/// layout; a glass uses the drink frames'.
class _LandscapeProductColumn extends StatefulWidget {
  final double s;
  final KioskCustomizeTheme theme;
  final Product product;
  final Widget choices;
  const _LandscapeProductColumn({
    required this.s,
    required this.theme,
    required this.product,
    required this.choices,
  });

  @override
  State<_LandscapeProductColumn> createState() =>
      _LandscapeProductColumnState();
}

class _LandscapeProductColumnState extends State<_LandscapeProductColumn> {
  @override
  Widget build(BuildContext context) {
    final double s = widget.s;
    final Product product = widget.product;
    final splash = Provider.of<SplashProvider>(context, listen: false);
    final KioskAuthProvider auth = context.watch<KioskAuthProvider>();
    final String image = KioskProductImageHelper.heroImageUrl(
      product: product,
      productImageBaseUrl: splash.baseUrls?.productImageUrl,
    );
    final bool wide = (KioskTrimmedImage.visibleAspect(image) ?? 0) > 1;
    final Rect photo = wide
        ? _LandscapeCustomizeSpec.photoWide
        : _LandscapeCustomizeSpec.photo;
    final double top = !auth.showImages
        ? _LandscapeCustomizeSpec.infoTopNoPhoto
        : wide
            ? _LandscapeCustomizeSpec.infoTopWide
            : _LandscapeCustomizeSpec.infoTop;

    return Stack(
      children: [
        if (auth.showImages)
          Positioned(
            left: photo.left * s,
            top: photo.top * s,
            width: photo.width * s,
            height: photo.height * s,
            child: KioskTrimmedImage(
              image: image,
              filterQuality: FilterQuality.high,
              loading: const SizedBox.shrink(),
              fallback: const SizedBox.shrink(),
              onMeasured: () {
                if (mounted) setState(() {});
              },
            ),
          ),
        Positioned(
          left: 0,
          right: 0,
          top: top * s,
          bottom: 0,
          // Fits in the frames; a long name or description scrolls instead of
          // pushing the squares under the footer.
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (wide
                            ? _LandscapeCustomizeSpec.infoHeightWide
                            : _LandscapeCustomizeSpec.infoHeight) *
                        s,
                  ),
                  child: Padding(
                    padding: EdgeInsets.only(
                        left: _LandscapeCustomizeSpec.inset * s,
                        bottom: 14 * s),
                    child: SizedBox(
                      width: _LandscapeCustomizeSpec.columnWidth * s,
                      child: _info(context, auth, wide),
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.only(
                      left: _LandscapeCustomizeSpec.choicesLeft * s),
                  child: widget.choices,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _info(BuildContext context, KioskAuthProvider auth, bool wide) {
    final double s = widget.s;
    final KioskCustomizeTheme theme = widget.theme;
    final Product product = widget.product;
    final String description = kioskProductDescription(product);
    final double price = product.price ?? 0;
    // The product's own allergens plus those of everything picked, so the
    // discs describe the item as it will be made.
    final Set<KioskAllergen> contained = {
      ...kioskProductAllergens(product),
      ..._selectedOptionAllergens(product, context.watch<ProductProvider>()),
    };
    final List<KioskAllergen> allergens = auth.allergenTagEnabled
        ? KioskAllergen.values.where(contained.contains).toList()
        : const [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Beside the name while they fit, on their own row when they do not:
        // exactly the difference between the drink and the food frames.
        Wrap(
          spacing: 10 * s,
          runSpacing: 9 * s,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            theme.name.block(Text(
              product.name ?? '',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.name.over(
                  loewExtraBold.copyWith(
                    fontSize: (wide
                            ? _LandscapeCustomizeSpec.nameSizeWide
                            : _LandscapeCustomizeSpec.nameSize) *
                        s,
                    height: 1.19,
                    letterSpacing: 0,
                    color: KioskColors.ink,
                  ),
                  KioskCustomizeTheme.nameSize),
            )),
            if (allergens.isNotEmpty)
              KioskTap(
                onTap: () => showKioskAllergenInfo(context, allergens.toSet()),
                child: _SheetAllergenDiscs(
                  allergens: allergens,
                  size: _LandscapeCustomizeSpec.badge * s,
                  glyph: _LandscapeCustomizeSpec.badgeGlyph * s,
                  gap: _LandscapeCustomizeSpec.badgeGap * s,
                ),
              ),
          ],
        ),
        if (description.isNotEmpty) ...[
          SizedBox(height: 10 * s),
          theme.description.block(Text(
            description,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: theme.description.over(
                swiss721Light.copyWith(
                  fontSize: _LandscapeCustomizeSpec.descriptionSize * s,
                  height: 1.2,
                  letterSpacing: 0,
                  color: KioskColors.ink,
                ),
                KioskCustomizeTheme.descriptionSize),
          )),
        ],
        if (price > 0) ...[
          SizedBox(height: 12 * s),
          theme.price.block(Text(
            PriceConverterHelper.convertPrice(
              price,
              discount: product.discount,
              discountType: product.discountType,
            ),
            maxLines: 1,
            style: theme.price.over(
                loewExtraBold.copyWith(
                  fontSize: _LandscapeCustomizeSpec.priceSize * s,
                  height: 1.2,
                  letterSpacing: 0,
                  color: KioskColors.ink,
                ),
                KioskCustomizeTheme.priceSize),
          )),
        ],
      ],
    );
  }
}

/// One square per pick, then a dashed square for every step without one. Four
/// per row; past eight, the eighth opens the full list. Tapping a square goes
/// to its step, × removes that pick.
class _LandscapeChosenSquares extends StatelessWidget {
  final double s;
  final KioskCustomizeTheme theme;
  final List<_StepPage> pages;
  final Product product;
  final ProductProvider productProvider;
  final ValueChanged<int> onPageTap;
  final VoidCallback onMore;
  const _LandscapeChosenSquares({
    required this.s,
    required this.theme,
    required this.pages,
    required this.product,
    required this.productProvider,
    required this.onPageTap,
    required this.onMore,
  });

  @override
  Widget build(BuildContext context) {
    final List<({_ChoiceEntry entry, String? vessel})> all = _entries(context);
    const int cap = _LandscapeCustomizeSpec.choicesMaxVisible;
    final bool overflowing = all.length > cap;
    final shown = overflowing
        ? [
            ...all.take(cap - 1),
            (
              entry: _ChoiceEntry.overflow(
                count: all.length - (cap - 1),
                label: kioskTranslate(context, 'more', 'More'),
                onTap: onMore,
              ),
              vessel: null,
            ),
          ]
        : all;
    const int columns = _LandscapeCustomizeSpec.choiceColumns;
    final double u = _LandscapeCustomizeSpec.choice * s;

    return SizedBox(
      width: (columns * _LandscapeCustomizeSpec.choicePitchX + 15) * s,
      height: (shown.length / columns).ceil() *
          _LandscapeCustomizeSpec.choicePitchY *
          s,
      child: Stack(
        children: [
          for (int i = 0; i < shown.length; i++)
            Positioned(
              left: (i % columns) * _LandscapeCustomizeSpec.choicePitchX * s,
              top: (i ~/ columns) * _LandscapeCustomizeSpec.choicePitchY * s,
              child: _LandscapeChoiceSquare(
                  u: u,
                  colors: theme.choices,
                  entry: shown[i].entry,
                  vessel: shown[i].vessel),
            ),
        ],
      ),
    );
  }

  List<({_ChoiceEntry entry, String? vessel})> _entries(BuildContext context) {
    final bool showImages = context.watch<KioskAuthProvider>().showImages;
    final splash = Provider.of<SplashProvider>(context, listen: false);
    final List<({_ChoiceEntry entry, String? vessel})> filled = [];
    final List<({_ChoiceEntry entry, String? vessel})> empty = [];

    for (int p = 0; p < pages.length; p++) {
      final _StepPage page = pages[p];
      final int before = filled.length;
      final AddOnGroup? group = page.addOnGroup;
      if (group != null) {
        for (final int i in _groupAddOnIndexes(product, group)) {
          if (i >= productProvider.addOnActiveList.length ||
              !productProvider.addOnActiveList[i]) {
            continue;
          }
          final AddOns addon = product.addOns![i];
          filled.add((
            entry: _ChoiceEntry.filled(
              name: (addon.name ?? '').trim(),
              image: showImages
                  ? _choiceImageUrl(_addonImageUrl(context, addon))
                  : '',
              quantity: productProvider.addOnQtyList[i] ?? 1,
              onTap: () => onPageTap(p),
              // Included, or a required single pick: can only be swapped.
              onRemove: addon.isDefault ||
                      (group.isSingle && _addOnGroupRequired(group))
                  ? null
                  : () => kioskRemoveAddOn(
                      context, product, productProvider, addon, i),
            ),
            vessel: null,
          ));
        }
      }
      for (final entry in page.variations) {
        if (entry.key >= productProvider.selectedVariations.length) continue;
        final Variation v = entry.value;
        final List<VariationValue> values = v.variationValues ?? [];
        final List<bool?> picked =
            productProvider.selectedVariations[entry.key];
        final bool removable =
            !(v.isRequired == true && v.isMultiSelect != true);
        for (int i = 0; i < values.length && i < picked.length; i++) {
          if (picked[i] != true) continue;
          final String name = (values[i].level ?? v.name ?? '').trim();
          final String? vessel =
              showImages && page.step == _CustomizeStep.cupOrCan
                  ? kioskLocalVesselAsset(name)
                  : null;
          filled.add((
            entry: _ChoiceEntry.filled(
              name: name,
              image: !showImages || vessel != null
                  ? ''
                  : _choiceImageUrl(KioskProductImageHelper.optionCardImageUrl(
                      value: values[i],
                      productImageBaseUrl: splash.baseUrls?.productImageUrl,
                    )),
              onTap: () => onPageTap(p),
              onRemove: removable
                  ? () => productProvider.setCartVariationIndex(
                      entry.key, i, product, v.isMultiSelect == true)
                  : null,
            ),
            vessel: vessel,
          ));
        }
      }
      if (filled.length == before) {
        empty.add((
          entry: _ChoiceEntry.placeholder(
            label: _landscapePageLabel(context, pages, page),
            onTap: () => onPageTap(p),
          ),
          vessel: null,
        ));
      }
    }
    return [...filled, ...empty];
  }
}

/// Figma `choice` (2305:14488) at [u]: a picked, empty (dashed "+") or "+N"
/// square centred over its caption, the × top-right, the count bottom-right.
class _LandscapeChoiceSquare extends StatelessWidget {
  final double u;
  final KioskSurfaceTheme colors;
  final _ChoiceEntry entry;

  /// Bundled cup / can picture, drawn instead of [_ChoiceEntry.image].
  final String? vessel;
  const _LandscapeChoiceSquare(
      {required this.u,
      required this.colors,
      required this.entry,
      this.vessel});

  static const double _thumbLeft =
      (KioskSheetSpacing.choiceTileWidth - KioskSheetSpacing.choiceThumb) / 2;

  Widget _chip(double size, Widget child) => Container(
        width: size * u,
        height: size * u,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.bg ?? KioskColors.card,
          shape: BoxShape.circle,
          border: Border.all(
              color: KioskColors.choiceBorder,
              width: KioskSheetSpacing.choiceThumbBorder * u),
        ),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    const double slop = KioskSheetSpacing.choiceRemoveHitSlop;
    final bool empty = !entry.filled && !entry.isOverflow;
    final double radius = KioskSheetSpacing.choiceThumbRadius * u;

    return SizedBox(
      width: KioskSheetSpacing.choiceTileWidth * u,
      height: (KioskSheetSpacing.choicePadTop +
              KioskSheetSpacing.choiceThumb +
              KioskSheetSpacing.choiceLabelGap +
              KioskSheetSpacing.choiceLabelHeight) *
          u,
      child: Stack(
        children: [
          // Tap area: this square's own column, not the overlap with the next.
          Positioned(
            left: 18 * u,
            right: 18 * u,
            top: 0,
            bottom: 0,
            child: KioskTap(onTap: entry.onTap, child: const SizedBox.expand()),
          ),
          Positioned(
            left: _thumbLeft * u,
            top: KioskSheetSpacing.choicePadTop * u,
            width: KioskSheetSpacing.choiceThumb * u,
            height: KioskSheetSpacing.choiceThumb * u,
            child: IgnorePointer(
              child: Container(
                alignment: Alignment.center,
                decoration: empty
                    ? null
                    : BoxDecoration(
                        color: colors.bg ?? KioskColors.card,
                        borderRadius: BorderRadius.circular(radius),
                        border: Border.all(
                            color: KioskColors.choiceBorder,
                            width: KioskSheetSpacing.choiceThumbBorder * u),
                      ),
                foregroundDecoration: empty
                    ? _DashedBorderDecoration(
                        color: colors.text ?? KioskColors.choiceEmpty,
                        strokeWidth: KioskSheetSpacing.choiceDashBorder * u,
                        radius: radius,
                      )
                    : null,
                child: empty
                    ? Text('+',
                        style: KioskTextStyles.choicePlus(u)
                            .copyWith(color: colors.text))
                    : entry.isOverflow
                        ? Text(entry.overflowText ?? '',
                            maxLines: 1,
                            style: KioskTextStyles.choiceMore(u)
                                .copyWith(color: colors.text))
                        : SizedBox.square(
                            dimension: KioskSheetSpacing.choiceImage * u,
                            child: vessel != null
                                ? _VesselImage(assetImage: vessel, image: '')
                                : _OptionImageSlot(
                                    image: entry.image ?? '',
                                    fit: BoxFit.contain),
                          ),
              ),
            ),
          ),
          Positioned(
            left: KioskSheetSpacing.choicePadH * u,
            right: KioskSheetSpacing.choicePadH * u,
            top: (KioskSheetSpacing.choicePadTop +
                    KioskSheetSpacing.choiceThumb +
                    KioskSheetSpacing.choiceLabelGap) *
                u,
            child: IgnorePointer(
              child: Text(
                entry.label.toUpperCase(),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: KioskTextStyles.choiceLabel(u, filled: !empty)
                    .copyWith(color: colors.text),
              ),
            ),
          ),
          if (entry.filled && entry.quantity > 1)
            Positioned(
              left: (_thumbLeft + KioskSheetSpacing.choiceQtyLeft) * u,
              top: (KioskSheetSpacing.choicePadTop +
                      KioskSheetSpacing.choiceQtyTop) *
                  u,
              child: IgnorePointer(
                child: _chip(
                  KioskSheetSpacing.choiceQty,
                  Text('${entry.quantity}',
                      maxLines: 1,
                      style: KioskTextStyles.choiceQty(u)
                          .copyWith(color: colors.text)),
                ),
              ),
            ),
          if (entry.filled && entry.onRemove != null)
            Positioned(
              key: const ValueKey('landscape-choice-remove'),
              left:
                  (_thumbLeft + KioskSheetSpacing.choiceRemoveLeft - slop) * u,
              top: 0,
              child: KioskTap(
                onTap: entry.onRemove,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                      slop * u,
                      (KioskSheetSpacing.choicePadTop +
                              KioskSheetSpacing.choiceRemoveTop) *
                          u,
                      slop * u,
                      slop * u),
                  child: _chip(
                    KioskSheetSpacing.choiceRemove,
                    SvgPicture.asset(Images.kioskSheetChipX,
                        width: KioskSheetSpacing.choiceRemoveIcon * u,
                        height: KioskSheetSpacing.choiceRemoveIcon * u,
                        colorFilter: _tint(colors.text)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Indexes of [group]'s add-ons in [Product.addOns], in catalogue order.
List<int> _groupAddOnIndexes(Product product, AddOnGroup group) => [
      for (final a in group.addons)
        if (product.indexOfAddOn(a.id) != null) product.indexOfAddOn(a.id)!,
    ]..sort();

/// Short name of a step for its empty square and the pop-up: "Add-ons" and
/// "Cup or can" while the product has one of them, else the group's own name.
String _landscapePageLabel(
    BuildContext context, List<_StepPage> pages, _StepPage page) {
  final bool only = pages.where((p) => p.step == page.step).length == 1;
  if (page.step == _CustomizeStep.addOns) {
    final String label = kioskTranslate(context, 'add_ons', 'Add-ons');
    return only ? label : _groupHeading(null, page.addOnGroup!.name, label);
  }
  if (page.step == _CustomizeStep.cupOrCan && only) {
    return kioskTranslate(context, 'cup_or_can', 'Cup or can');
  }
  if (page.isSize && page.variations.length > 1) {
    return kioskTranslate(context, 'size', 'Size');
  }
  return _groupHeading(null, page.variations.first.value.name,
      kioskTranslate(context, 'choose_an_option', 'Choose an option'));
}

// ---------------------------------------------------------------------------
// One step: question + options
// ---------------------------------------------------------------------------

class _LandscapeStepBody extends StatelessWidget {
  final double s;
  final KioskCustomizeTheme theme;
  final Product product;
  final _StepPage page;
  final ProductProvider productProvider;
  const _LandscapeStepBody({
    required this.s,
    required this.theme,
    required this.product,
    required this.page,
    required this.productProvider,
  });

  double get _u => _LandscapeCustomizeSpec.tile * s;

  @override
  Widget build(BuildContext context) {
    const double bleed = _LandscapeCustomizeSpec.gridBleed;
    final double gap = KioskSheetSpacing.gridGap * _u;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: (_LandscapeCustomizeSpec.gridTop -
                  _LandscapeCustomizeSpec.bodyTop -
                  bleed +
                  _LandscapeQuestion.extra(theme)) *
              s,
          child: Padding(
            padding: EdgeInsets.only(left: bleed * s),
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: _LandscapeCustomizeSpec.gridWidth * s,
                child: _LandscapeQuestion(
                    s: s, theme: theme, question: _question(context)),
              ),
            ),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(bleed * s, bleed * s, bleed * s,
                _LandscapeCustomizeSpec.gridToFooter * s),
            child: SizedBox(
              // A hair over, so rounding never drops the last tile of a row.
              width: (_LandscapeCustomizeSpec.gridWidth + 0.5) * s,
              child: Wrap(
                spacing: gap,
                runSpacing: gap,
                clipBehavior: Clip.none,
                children: page.addOnGroup != null
                    ? _addOnTiles(context, page.addOnGroup!)
                    : _variationTiles(context),
              ),
            ),
          ),
        ),
      ],
    );
  }

  _SheetQuestion _question(BuildContext context) {
    final AddOnGroup? group = page.addOnGroup;
    if (group != null) {
      final bool required = _addOnGroupRequired(group);
      return _SheetQuestion(
        title: _groupHeading(group.headingText, group.name,
            kioskTranslate(context, 'add_ons', 'Add-ons')),
        required: required,
        helper: withFreeCount(
            context,
            _helper(context,
                single: group.isSingle, required: required, max: group.max),
            ComplimentaryHelper.announcedForAddOns(group)),
      );
    }
    final Variation v = page.variations.first.value;
    final bool required =
        page.variations.any((e) => e.value.isRequired == true);
    final String fallback = page.isSize
        ? kioskTranslate(context, 'size', 'Size')
        : page.step == _CustomizeStep.cupOrCan
            ? kioskTranslate(context, 'can_or_cup', 'Can or cup?')
            : kioskTranslate(context, 'choose_an_option', 'Choose an option');
    return _SheetQuestion(
      title: page.isSize && page.variations.length > 1
          ? fallback
          : _groupHeading(v.headingText, v.name, fallback),
      required: required,
      helper: withFreeCount(
          context,
          _helper(context,
              single: v.isMultiSelect != true, required: required, max: v.max),
          page.variations.length == 1
              ? ComplimentaryHelper.announcedForVariation(v)
              : 0),
    );
  }

  /// From the group's own selection rules, as portrait words them.
  String _helper(BuildContext context,
      {required bool single, required bool required, int? max}) {
    if (single && required) {
      return kioskTranslate(context, 'landscape_choose_one', 'Choose 1');
    }
    final String upTo = kioskTranslate(context, 'choose_up_to', 'Choose up to');
    if (single) return '$upTo 1';
    if (max != null && max > 0) return '$upTo $max';
    return kioskTranslate(context, 'landscape_choose_as_many',
        'Choose as many as you like. Each portion is charged.');
  }

  Set<KioskAllergen> _allergens(BuildContext context, List<ProductTag> tags) =>
      Provider.of<KioskAuthProvider>(context, listen: false).allergenTagEnabled
          ? kioskTagAllergens(tags)
          : const {};

  List<Widget> _addOnTiles(BuildContext context, AddOnGroup group) {
    final bool showImages = context.watch<KioskAuthProvider>().showImages;
    final ProductProvider pp = productProvider;
    final List<AddOns> addons = [
      for (final a in group.addons)
        if (product.indexOfAddOn(a.id) != null) a,
    ];
    String imageOf(AddOns a) =>
        showImages ? _choiceImageUrl(_addonImageUrl(context, a)) : '';
    // Photo tiles for the whole group as soon as one option has a photo.
    final bool photos = addons.any((a) => imageOf(a).isNotEmpty);
    final List<int> groupIndexes = _groupAddOnIndexes(product, group);
    final List<int> defaultIndexes = [
      for (final a in addons)
        if (a.isDefault) product.indexOfAddOn(a.id)!,
    ];

    void toggle(AddOns addon, int index, bool nowSelected) {
      final auth = Provider.of<KioskAuthProvider>(context, listen: false);
      KioskCustomizeAnalytics.instance.track(
        nowSelected
            ? KioskCustomizeEvent.addOnSelected
            : KioskCustomizeEvent.addOnDeselected,
        experience: auth.orderingExperience,
        productId: product.id,
        branchId: auth.branchId,
        deviceId: auth.deviceId,
        addOnId: addon.id,
        value: addon.name,
      );
      pp.toggleAddOnInGroup(
        index: index,
        isSingle: group.isSingle,
        groupIndexes: groupIndexes,
        isRequired: group.isRequired,
        maxSelect: group.max,
        defaultIndexes: defaultIndexes,
      );
    }

    return [
      for (final addon in addons)
        () {
          final int index = product.indexOfAddOn(addon.id)!;
          final bool selected =
              index < pp.addOnActiveList.length && pp.addOnActiveList[index];
          final int qty = index < pp.addOnQtyList.length
              ? (pp.addOnQtyList[index] ?? 1)
              : 1;
          return AddOnCapFade(
            blocked: pp.isAddOnBlocked(product, group, addon),
            child: _SheetOptionTile(
              theme: theme,
              u: _u,
              imageGrid: photos,
              image: imageOf(addon),
              label: addon.name ?? '',
              price: selected && isAddOnFree(pp, product, addon, qty)
                  ? complimentaryFreeLabel(context)
                  : _sheetPrice(context, addon.effectivePrice),
              allergens: _allergens(context, addon.allergens),
              selected: selected,
              quantity: selected && group.showsStepper(addon) ? qty : null,
              canIncrement: pp.canAddMoreOfAddOn(index),
              onIncrement: () => pp.setAddOnQuantity(true, index),
              onDecrement: () => qty > 1
                  ? pp.setAddOnQuantity(false, index)
                  : toggle(addon, index, false),
              onTap: () {
                // Included with the product: nothing to switch.
                if (!addon.isDefault) toggle(addon, index, !selected);
              },
            ),
          );
        }(),
    ];
  }

  List<Widget> _variationTiles(BuildContext context) {
    final splash = Provider.of<SplashProvider>(context, listen: false);
    final bool showImages = context.watch<KioskAuthProvider>().showImages;
    final bool vessel = page.step == _CustomizeStep.cupOrCan;
    String imageOf(VariationValue v) => !showImages
        ? ''
        : _choiceImageUrl(KioskProductImageHelper.optionCardImageUrl(
            value: v,
            productImageBaseUrl: splash.baseUrls?.productImageUrl,
          ));
    final bool photos = page.variations.any((e) =>
        (e.value.variationValues ?? []).any((v) => imageOf(v).isNotEmpty));

    return [
      for (final entry in page.variations)
        for (int i = 0; i < (entry.value.variationValues?.length ?? 0); i++)
          () {
            final Variation v = entry.value;
            final VariationValue value = v.variationValues![i];
            final String label = (value.level ?? v.name ?? '').trim();
            final double price = value.optionPrice ?? 0;
            final bool selected =
                productProvider.selectedVariations[entry.key][i] ?? false;
            final String priceLabel =
                isOptionFree(productProvider, entry.key, v, i)
                    ? complimentaryFreeLabel(context)
                    : _sheetPrice(context, price);
            void onTap() => _pickVariation(context, entry.key, v, i);

            if (vessel && showImages) {
              return _LandscapeVesselCard(
                s: s,
                theme: theme,
                label: label,
                price: price > 0 ? priceLabel : null,
                assetImage: kioskLocalVesselAsset(label),
                image: imageOf(value),
                selected: selected,
                onTap: onTap,
              );
            }
            return _SheetOptionTile(
              theme: theme,
              u: _u,
              imageGrid: photos,
              image: imageOf(value),
              label: label,
              price: priceLabel,
              allergens: _allergens(context, value.allergens),
              selected: selected,
              onTap: onTap,
            );
          }(),
    ];
  }

  void _pickVariation(BuildContext context, int group, Variation v, int value) {
    if (page.step == _CustomizeStep.cupOrCan) {
      final auth = Provider.of<KioskAuthProvider>(context, listen: false);
      KioskCustomizeAnalytics.instance.track(
        KioskCustomizeEvent.cupOrCanSelected,
        experience: auth.orderingExperience,
        productId: product.id,
        branchId: auth.branchId,
        deviceId: auth.deviceId,
        value: v.variationValues![value].level?.trim() ?? '',
      );
    }
    productProvider.setCartVariationIndex(
        group, value, product, v.isMultiSelect!);
    productProvider.checkIsRequiredSelected(
      index: group,
      isMultiSelect: v.isMultiSelect!,
      variations: productProvider.selectedVariations[group],
      min: v.min,
      max: v.max,
    );
  }
}

/// Question + OPTIONAL / REQUIRED pill, helper line under it. Line heights are
/// Figma's (34 and 21); Loew's own are taller and would shrink the title.
class _LandscapeQuestion extends StatelessWidget {
  final double s;
  final KioskCustomizeTheme theme;
  final _SheetQuestion question;
  const _LandscapeQuestion(
      {required this.s, required this.theme, required this.question});

  static const double _row = 34;
  static const double _pill = 33.4;
  // The helper keeps the app's default line height.
  static const double _helper = KioskCustomizeTheme.helperSize *
      _helperLine *
      _LandscapeCustomizeSpec.tile;
  static const double _helperLine = 1.43;

  // A theme size larger than the built-in one needs taller rows, as in
  // portrait's _SheetQuestionBlock.
  static double _pillFor(KioskCustomizeTheme t) => t.badge?.size == null
      ? _pill
      : math.max(
          _pill,
          (t.badge.sizeOr(0) * 1.2 +
                  2 *
                      (KioskSheetSpacing.pillPadV +
                          KioskSheetSpacing.pillBorder)) *
              _LandscapeCustomizeSpec.tile);
  static double _rowFor(KioskCustomizeTheme t) => math.max(
      math.max(_row, _pillFor(t)),
      t.title.sizeOr(0) * 1.19 * _LandscapeCustomizeSpec.tile);
  static double _helperFor(KioskCustomizeTheme t) => math.max(
      _helper, t.helper.sizeOr(0) * _helperLine * _LandscapeCustomizeSpec.tile);

  /// Canvas px this block is taller than the design's, 0 without theme sizes.
  static double extra(KioskCustomizeTheme t) =>
      _rowFor(t) - _row + _helperFor(t) - _helper;

  @override
  Widget build(BuildContext context) {
    final double u = _LandscapeCustomizeSpec.tile * s;
    final TextStyle helper = theme.helper
        .over(KioskTextStyles.helper(u), KioskCustomizeTheme.helperSize);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: _rowFor(theme) * s,
          child: Row(
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: theme.title.block(Text(question.title,
                      maxLines: 1,
                      softWrap: false,
                      style: theme.title.over(
                          KioskTextStyles.question(u).copyWith(height: 1.19),
                          KioskCustomizeTheme.titleSize))),
                ),
              ),
              SizedBox(width: KioskSheetSpacing.questionPillGap * u),
              Container(
                height: _pillFor(theme) * s,
                padding: EdgeInsets.symmetric(
                    horizontal: KioskSheetSpacing.pillPadH * u),
                decoration: BoxDecoration(
                  color: theme.badge?.bg,
                  borderRadius:
                      BorderRadius.circular(KioskSheetSpacing.pillRadius * u),
                  border: Border.all(
                      color: theme.badge?.color ?? KioskColors.ink,
                      width: KioskSheetSpacing.pillBorder * u),
                ),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    (question.required
                            ? kioskTranslate(context, 'required', 'Required')
                            : kioskTranslate(context, 'optional', 'Optional'))
                        .toUpperCase(),
                    maxLines: 1,
                    style: theme.badge.over(
                        KioskTextStyles.requirementPill(u)
                            .copyWith(height: 1.2),
                        KioskCustomizeTheme.badgeSize),
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: KioskSheetSpacing.questionHelperGap * u),
        _capThemed(
          theme.helper,
          maxHeight: _helperFor(theme) * s,
          child: theme.helper.block(Transform.translate(
            // Measured for the built-in font only.
            offset: Offset(
                0,
                theme.helper?.font != null
                    ? 0
                    : KioskSheetSpacing.swissGlyphShiftEm * helper.fontSize!),
            child: Text(question.helper,
                maxLines: 1, softWrap: false, style: helper),
          )),
        ),
      ],
    );
  }
}

/// Cup / can card (Figma 2780:2234): picture standing on one base line, name
/// under it, radio top-right.
class _LandscapeVesselCard extends StatelessWidget {
  final double s;
  final KioskCustomizeTheme theme;
  final String label;
  final String? price;
  final String? assetImage;
  final String image;
  final bool selected;
  final VoidCallback onTap;
  const _LandscapeVesselCard({
    required this.s,
    required this.theme,
    required this.label,
    required this.price,
    required this.assetImage,
    required this.image,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final double u = _LandscapeCustomizeSpec.tile * s;
    // The cup is drawn smaller than its slot; the can fills the height.
    final bool cup = assetImage == Images.kioskCupImage;
    final TextStyle priceStyle = theme.optionPrice.over(
        KioskTextStyles.optionPrice(u), KioskCustomizeTheme.optionPriceSize);
    // What the card has left under the picture.
    final double labelRoom = (_LandscapeCustomizeSpec.vesselHeight -
            _LandscapeCustomizeSpec.vesselPhotoHeight -
            _LandscapeCustomizeSpec.vesselLabelGap -
            2) *
        s;
    return KioskTap(
      onTap: onTap,
      child: AnimatedContainer(
        duration: _kSheetPickDuration,
        curve: Curves.easeOut,
        width: _LandscapeCustomizeSpec.vesselWidth * s,
        height: _LandscapeCustomizeSpec.vesselHeight * s,
        decoration: BoxDecoration(
          color: theme.cardBg(selected: selected) ?? KioskColors.card,
          borderRadius: BorderRadius.circular(KioskSheetSpacing.tileRadius * u),
          border: Border.all(
            color: selected
                ? (theme.optionSelected.text ?? KioskColors.ink)
                : KioskColors.cardBorder,
            width: (selected
                    ? KioskSheetSpacing.tileBorderSelected
                    : KioskSheetSpacing.tileBorder) *
                u,
            strokeAlign: BorderSide.strokeAlignOutside,
          ),
        ),
        child: Stack(
          children: [
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: _LandscapeCustomizeSpec.vesselPhotoWidth * s,
                    height: _LandscapeCustomizeSpec.vesselPhotoHeight * s,
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: SizedBox(
                        width: (cup
                                ? _LandscapeCustomizeSpec.cupWidth
                                : _LandscapeCustomizeSpec.vesselPhotoWidth) *
                            s,
                        height: (cup
                                ? _LandscapeCustomizeSpec.cupHeight
                                : _LandscapeCustomizeSpec.vesselPhotoHeight) *
                            s,
                        child:
                            _VesselImage(assetImage: assetImage, image: image),
                      ),
                    ),
                  ),
                  SizedBox(height: _LandscapeCustomizeSpec.vesselLabelGap * s),
                  _capThemed(
                    theme.optionName?.size != null ||
                            theme.optionName?.font != null
                        ? theme.optionName
                        : theme.optionPrice,
                    maxHeight: labelRoom,
                    child: theme.optionName.block(Text.rich(
                      TextSpan(
                        text: label,
                        children: [
                          if (price != null) ...[
                            TextSpan(text: '  ', style: priceStyle),
                            TextSpan(
                                text: price,
                                style: priceStyle.copyWith(
                                    backgroundColor: theme.optionPrice?.bg)),
                          ],
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.optionName.over(
                          loewBold.copyWith(
                            fontSize: _LandscapeCustomizeSpec.vesselLabel * s,
                            height: 1.2,
                            letterSpacing: 0,
                            color: KioskColors.ink,
                          ),
                          KioskCustomizeTheme.optionNameSize),
                    )),
                  ),
                ],
              ),
            ),
            Positioned(
              top: KioskSheetSpacing.radioInset * u,
              right: KioskSheetSpacing.radioInset * u,
              child: SvgPicture.asset(
                selected ? Images.kioskSheetRadioOn : Images.kioskSheetRadioOff,
                width: KioskSheetSpacing.radio * u,
                height: KioskSheetSpacing.radio * u,
                colorFilter: selected ? _tint(theme.optionSelected.text) : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Footer
// ---------------------------------------------------------------------------

/// PREVIOUS + NEXT / ADD TO ORDER, both with the running total.
class _LandscapeCustomizeFooter extends StatelessWidget {
  final double s;
  final KioskCustomizeTheme theme;
  final Product product;
  final bool isLastStep;
  final bool canAdvance;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onAdd;
  const _LandscapeCustomizeFooter({
    required this.s,
    required this.theme,
    required this.product,
    required this.isLastStep,
    required this.canAdvance,
    required this.onPrevious,
    required this.onNext,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final String total = PriceConverterHelper.convertPrice(
        kioskLineTotal(buildKioskCartModel(context, product)));
    final String verb = (isLastStep
            ? kioskTranslate(context, 'landscape_add_to_order', 'Add to order')
            : kioskTranslate(context, 'next', 'Next'))
        .toUpperCase();

    return Align(
      alignment: Alignment.topCenter,
      child: Row(
        children: [
          Expanded(
            child: _button(
              key: const ValueKey('landscape-customize-previous'),
              label:
                  kioskTranslate(context, 'previous', 'Previous').toUpperCase(),
              filled: false,
              onTap: onPrevious,
            ),
          ),
          SizedBox(width: _LandscapeCustomizeSpec.buttonGap * s),
          Expanded(
            child: _button(
              key: const ValueKey('landscape-customize-primary'),
              label: '$verb $total',
              filled: true,
              onTap: canAdvance ? (isLastStep ? onAdd : onNext) : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _button({
    required Key key,
    required String label,
    required bool filled,
    required VoidCallback? onTap,
  }) {
    final KioskTextTheme? text = filled ? theme.primary : theme.secondary;
    return KioskTap(
      key: key,
      onTap: onTap,
      child: Container(
        height: _LandscapeCustomizeSpec.buttonHeight * s,
        alignment: Alignment.center,
        padding: EdgeInsets.symmetric(horizontal: 16 * s),
        decoration: BoxDecoration(
          color: !filled
              ? text?.bg
              : onTap == null
                  ? (text?.bg
                          ?.withValues(alpha: KioskColors.primaryDisabled.a) ??
                      KioskColors.primaryDisabled)
                  : (text?.bg ?? KioskColors.ink),
          borderRadius:
              BorderRadius.circular(_LandscapeCustomizeSpec.buttonRadius * s),
          border: filled
              ? null
              : Border.all(color: text?.color ?? KioskColors.ink, width: 2 * s),
        ),
        // Longer translations shrink to fit.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: text.over(
                (filled ? loewExtraBold : loewBold).copyWith(
                  fontSize: _LandscapeCustomizeSpec.buttonFont * s,
                  letterSpacing: 0,
                  color: filled ? KioskColors.onInk : KioskColors.ink,
                ),
                KioskCustomizeTheme.buttonSize),
          ),
        ),
      ),
    );
  }
}
