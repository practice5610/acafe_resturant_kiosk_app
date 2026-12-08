part of 'kiosk_product_customize_sheet.dart';

// ===========================================================================
// PORTRAIT CUSTOMIZE SHEET — Figma 2660:1069 / 1307 / 1547 / 1792 / 2015
// ===========================================================================
// The five Figma frames are ONE bottom sheet in different states. This file
// draws that sheet for Version B (the step flow) on a portrait kiosk. Every
// selection, validation, price and navigation call is the step flow's own
// ([_KioskProductCustomizeStepScreenState] + ProductProvider); only the
// presentation lives here. Landscape never reaches this code.
//
// Sizes are Figma px x one unit `u = width / 2572` (KioskSheetSpacing).
// Height is content-driven: max(Figma's 2781 floor, header + this step's grid +
// footer), capped where the sheet would cover the menu header. Only at that
// cap does the step body scroll.
// ===========================================================================

const Duration _kSheetStepDuration = Duration(milliseconds: 280);

/// A pick or a removal: long enough to see, short enough not to wait for.
const Duration _kSheetPickDuration = Duration(milliseconds: 180);

/// "+ €0.90", or "Included" when the option costs nothing.
String _sheetPrice(BuildContext context, double delta) => delta > 0
    ? '+ ${PriceConverterHelper.convertPrice(delta)}'
    : kioskTranslate(context, 'included', 'Included');

/// This kiosk's customize overrides; rebuilds the caller when admin saves.
KioskCustomizeTheme _customizeTheme(BuildContext context) => context
    .select<KioskAuthProvider, KioskTheme>((a) => a.portraitTheme)
    .customize;

/// Recolours a black line icon, or leaves the file as drawn.
ColorFilter? _tint(Color? color) =>
    color == null ? null : ColorFilter.mode(color, BlendMode.srcIn);

/// Text with a theme size can outgrow the fixed slot it sits in: shrink the
/// block to fit. Without a theme size the widget is returned untouched.
Widget _fitThemed(List<KioskTextTheme?> texts,
        {required Widget child, Alignment alignment = Alignment.center}) =>
    texts.every((t) => t?.size == null && t?.font == null)
        ? child
        : LayoutBuilder(
            builder: (context, box) => FittedBox(
              fit: BoxFit.scaleDown,
              alignment: alignment,
              child: SizedBox(width: box.maxWidth, child: child),
            ),
          );

/// As [_fitThemed], for one text in a column that gives it no height limit.
Widget _capThemed(KioskTextTheme? text,
        {required double maxHeight, required Widget child}) =>
    text?.size == null && text?.font == null
        ? child
        : ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: FittedBox(fit: BoxFit.scaleDown, child: child),
          );

extension _PortraitSheetBuild on _KioskProductCustomizeStepScreenState {
  Widget _buildPortraitSheet(BuildContext context) {
    final KioskCustomizeTheme theme = _customizeTheme(context);
    return Material(
      type: MaterialType.transparency,
      child: Consumer<ProductProvider>(
        builder: (context, productProvider, _) => LayoutBuilder(
          builder: (context, constraints) {
            _lastExperience = experienceOf(context);
            final double u = constraints.maxWidth / KioskSpacing.frameWidth;
            final EdgeInsets safe = MediaQuery.paddingOf(context);
            final double maxHeight = constraints.maxHeight -
                math.max(KioskSheetSpacing.maxTop * u, safe.top);

            return Align(
              alignment: Alignment.bottomCenter,
              child: ValueListenableBuilder<int>(
                valueListenable: _pageIndex,
                builder: (context, current, _) {
                  final _StepPage page = _pages[current];
                  final double content = (KioskSheetSpacing.gridTop +
                              _SheetQuestionBlock.extra(theme) +
                              _sheetGridHeight(context, page) +
                              KioskSheetSpacing.gridToFooter +
                              KioskSheetSpacing.footerHeight) *
                          u +
                      safe.bottom;
                  final double floor =
                      KioskSheetSpacing.minHeight * u + safe.bottom;
                  final double height =
                      math.min(maxHeight, math.max(floor, content));
                  final bool scrolls = content > maxHeight + 0.5;
                  final double footer =
                      KioskSheetSpacing.footerHeight * u + safe.bottom;

                  return AnimatedContainer(
                    duration: _kSheetStepDuration,
                    curve: Curves.easeInOut,
                    // Width is NOT animated: only the content-driven height
                    // grows / shrinks between steps.
                    width: double.infinity,
                    height: height,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: theme.screenBg ?? KioskColors.cream,
                      borderRadius: BorderRadius.vertical(
                          top: Radius.circular(KioskRadius.sheet * u)),
                    ),
                    child: Stack(
                      children: [
                        // ---- Fixed chrome: never part of the slide. ----
                        Positioned(
                          left: KioskSheetSpacing.inset * u,
                          top: KioskSheetSpacing.closeTop * u,
                          child: _SheetCloseButton(
                            u: u,
                            theme: theme,
                            onTap: () => KioskDiscardGuard.close(
 context, () => KioskNavigationHelper.popOrNavigate(
                              context,
                              fallback: RouterHelper.getKioskMenuRoute,
                            )),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          top: KioskSheetSpacing.stepTop * u,
                          child: ValueListenableBuilder<int>(
                            valueListenable: _furthestStep,
                            builder: (context, furthest, _) => _SheetStepBar(
                              u: u,
                              theme: theme,
                              count: _steps.length,
                              current: _stepIndex.value,
                              furthest: furthest,
                              onTap: (i) {
                                _goToStep(i);
                                track(context, KioskCustomizeEvent.stepViewed,
                                    step: _steps[i].analyticsName);
                              },
                            ),
                          ),
                        ),
                        _SheetProductHeader(u: u, theme: theme, product: product),
                        Positioned(
                          left: KioskSheetSpacing.choicesLeft * u,
                          right: 0,
                          top: KioskSheetSpacing.choicesTop * u,
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            // A pick added or removed cross-fades the row.
                            child: AnimatedSwitcher(
                              duration: _kSheetPickDuration,
                              layoutBuilder: (current, previous) => Stack(
                                alignment: Alignment.topLeft,
                                children: [
                                  // The fading-out row must not take taps.
                                  for (final p in previous) IgnorePointer(child: p),
                                  if (current != null) current,
                                ],
                              ),
                              child: _YourChoicesRow(
                              key: ValueKey(
                                  '${productProvider.addOnActiveList}${productProvider.selectedVariations}'),
                              s: u * KioskSheetSpacing.choiceTileScale,
                              sheetTile: (entry) =>
                                  _SheetChoiceTile(
                                      u: u, theme: theme, entry: entry),
                              steps: _steps,
                              currentStep: _stepIndex.value,
                              sections: _sections,
                              product: product,
                              productProvider: productProvider,
                              onStepTap: _goToStep,
                              maxVisible: KioskSheetSpacing.choicesMaxVisible,
                              onOverflow: () => _showPortraitChoices(context),
                            ),
                            ),
                          ),
                        ),
                        // ---- Step body: the only part that slides. ----
                        Positioned(
                          left: 0,
                          right: 0,
                          top: KioskSheetSpacing.bodyTop * u,
                          bottom: footer,
                          child: ClipRect(
                            child: AnimatedSwitcher(
                              duration: _kSheetStepDuration,
                              switchInCurve: Curves.easeInOut,
                              switchOutCurve: Curves.easeInOut,
                              layoutBuilder: (currentChild, previous) => Stack(
                                alignment: Alignment.topLeft,
                                children: [
                                  ...previous,
                                  if (currentChild != null) currentChild,
                                ],
                              ),
                              transitionBuilder: (child, animation) {
                                final bool incoming =
                                    child.key == ValueKey<int>(current);
                                final double from = incoming
                                    ? (_forward ? 1.0 : -1.0)
                                    : (_forward ? -1.0 : 1.0);
                                return SlideTransition(
                                  position: Tween<Offset>(
                                    begin: Offset(from, 0),
                                    end: Offset.zero,
                                  ).animate(animation),
                                  child: child,
                                );
                              },
                              child: KeyedSubtree(
                                key: ValueKey<int>(current),
                                child: SingleChildScrollView(
                                  // No scrolling while the step fits: only at
                                  // the height cap does the body scroll.
                                  physics: scrolls
                                      ? const ClampingScrollPhysics()
                                      : const NeverScrollableScrollPhysics(),
                                  padding: EdgeInsets.fromLTRB(
                                    KioskSheetSpacing.inset * u,
                                    0,
                                    KioskSheetSpacing.inset * u,
                                    KioskSheetSpacing.gridToFooter * u,
                                  ),
                                  child: _sheetStepBody(context, u, page,
                                      productProvider, theme),
                                ),
                              ),
                            ),
                          ),
                        ),
                        // ---- Footer: pinned. ----
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          height: footer,
                          child: _SheetFooter(
                            u: u,
                            theme: theme,
                            product: product,
                            isLastStep: current == _pages.length - 1,
                            canAdvance: _isPageSatisfied(
                                context, productProvider, page),
                            onPrevious: () => _back(context),
                            onNext: () => _next(context, productProvider),
                            onAddToCart: () =>
                                _addToCart(context, productProvider),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }

  /// Option count on [page], and whether it draws the large 2-up image cards
  /// (the cup/can step) instead of the compact 3-up tiles.
  ({int count, bool large}) _sheetOptions(_StepPage page) {
    if (page.addOnGroup != null) {
      final int count = page.addOnGroup!.addons
          .where((a) => product.indexOfAddOn(a.id) != null)
          .length;
      return (count: count, large: false);
    }
    final int count = page.variations
        .fold<int>(0, (n, e) => n + (e.value.variationValues?.length ?? 0));
    return (count: count, large: page.step == _CustomizeStep.cupOrCan);
  }

  /// Natural grid height in Figma px — every tile is a fixed size, so the
  /// sheet's height is known without measuring.
  double _sheetGridHeight(BuildContext context, _StepPage page) {
    final opts = _sheetOptions(page);
    if (opts.count == 0) return 0;
    final bool showImages = context.read<KioskAuthProvider>().showImages;
    final bool large = opts.large && showImages;
    final bool imageGrid = !large && _sheetImageGrid(context, page);
    final int columns = (large
            ? KioskSheetSpacing.cardColumns
            : imageGrid
                ? KioskSheetSpacing.imageTileColumns
                : KioskSheetSpacing.tileColumns)
        .toInt();
    final int rows = (opts.count / columns).ceil();
    final double tile = large
        ? KioskSheetSpacing.cardHeight
        : imageGrid
            ? KioskSheetSpacing.imageTileHeight
            : KioskSheetSpacing.tileHeight;
    return rows * tile + (rows - 1) * KioskSheetSpacing.gridGap;
  }

  /// THE grid rule, per group: IMAGE grid when any option in [page]'s group
  /// has art (AddOns.image / VariationValue.image, resolved like the summary
  /// strip); TEXT grid otherwise. No product / category branching.
  bool _sheetImageGrid(BuildContext context, _StepPage page) {
    if (!context.read<KioskAuthProvider>().showImages) return false;
    final splash = Provider.of<SplashProvider>(context, listen: false);
    if (page.addOnGroup != null) {
      return page.addOnGroup!.addons.any((a) =>
          product.indexOfAddOn(a.id) != null &&
          _choiceImageUrl(_addonImageUrl(context, a)).isNotEmpty);
    }
    return page.variations.any((e) => (e.value.variationValues ?? [])
        .any((v) => _choiceImageUrl(KioskProductImageHelper.optionCardImageUrl(
              value: v,
              productImageBaseUrl: splash.baseUrls?.productImageUrl,
            )).isNotEmpty));
  }

  /// Question block + option grid for one group.
  Widget _sheetStepBody(BuildContext context, double u, _StepPage page,
      ProductProvider productProvider, KioskCustomizeTheme theme) {
    final _SheetQuestion q = _sheetQuestion(context, page);
    final bool showImages = context.watch<KioskAuthProvider>().showImages;
    final List<Widget> tiles =
        _sheetTiles(context, u, page, productProvider, theme,
            showImages: showImages);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SheetQuestionBlock(u: u, theme: theme, question: q),
        SizedBox(
            height: (KioskSheetSpacing.gridTop -
                    KioskSheetSpacing.bodyTop -
                    _SheetQuestionBlock.height) *
                u),
        Wrap(
          spacing: KioskSheetSpacing.gridGap * u,
          runSpacing: KioskSheetSpacing.gridGap * u,
          clipBehavior: Clip.none,
          children: tiles,
        ),
      ],
    );
  }

  _SheetQuestion _sheetQuestion(BuildContext context, _StepPage page) {
    final AddOnGroup? group = page.addOnGroup;
    if (group != null) {
      return _SheetQuestion(
        title: _groupHeading(group.headingText, group.name,
            kioskTranslate(context, 'add_ons', 'Add-ons')),
        required: group.isRequired,
        helper: withFreeCount(
            context,
            _sheetHelper(context,
                single: group.isSingle,
                required: group.isRequired,
                max: group.max),
            ComplimentaryHelper.announcedForAddOns(group)),
      );
    }
    final Variation v = page.variations.first.value;
    final String fallback = page.isSize
        ? (getTranslated('size', context) ?? 'Size')
        : page.step == _CustomizeStep.cupOrCan
            ? (getTranslated('can_or_cup', context) ?? 'Can or cup?')
            : (getTranslated('choose_an_option', context) ??
                'Choose an option');
    final bool required =
        page.variations.any((e) => e.value.isRequired == true);
    return _SheetQuestion(
      title: page.isSize && page.variations.length > 1
          ? fallback
          : _groupHeading(v.headingText, v.name, fallback),
      required: required,
      helper: withFreeCount(
          context,
          _sheetHelper(context,
              single: v.isMultiSelect != true, required: required, max: v.max),
          page.variations.length == 1
              ? ComplimentaryHelper.announcedForVariation(v)
              : 0),
    );
  }

  /// "Choose 1" / "Choose up to N" / "Choose as many as you like…", from the
  /// group's own selection rules.
  String _sheetHelper(BuildContext context,
      {required bool single, required bool required, int? max}) {
    final String upTo = kioskTranslate(context, 'choose_up_to', 'Choose up to');
    if (single) {
      return required
          ? kioskTranslate(context, 'choose_exactly_one', 'Choose 1')
          : '$upTo 1';
    }
    if (max != null && max > 0) return '$upTo $max';
    return kioskTranslate(context, 'choose_as_many_charged',
        'Choose as many as you like. Each portion is charged.');
  }

  List<Widget> _sheetTiles(BuildContext context, double u, _StepPage page,
      ProductProvider pp, KioskCustomizeTheme theme,
      {required bool showImages}) {
    final splash = Provider.of<SplashProvider>(context, listen: false);
    final AddOnGroup? group = page.addOnGroup;
    final bool imageGrid = _sheetImageGrid(context, page);
    // Same resolution as the summary strip (_YourChoicesRow): the option's
    // own art only, base URL + file, empty when there is none.
    String imageOf(AddOns a) =>
        showImages ? _choiceImageUrl(_addonImageUrl(context, a)) : '';
    String variationImage(VariationValue v) =>
        _choiceImageUrl(KioskProductImageHelper.optionCardImageUrl(
          value: v,
          productImageBaseUrl: splash.baseUrls?.productImageUrl,
        ));

    if (group != null) {
      final List<int> groupIndexes = [
        for (final a in group.addons)
          if (product.indexOfAddOn(a.id) != null) product.indexOfAddOn(a.id)!,
      ];
      final List<int> defaultIndexes = [
        for (final a in group.addons)
          if (a.isDefault && product.indexOfAddOn(a.id) != null)
            product.indexOfAddOn(a.id)!,
      ];
      void toggle(int index) => pp.toggleAddOnInGroup(
            index: index,
            isSingle: group.isSingle,
            groupIndexes: groupIndexes,
            isRequired: group.isRequired,
            maxSelect: group.max,
            defaultIndexes: defaultIndexes,
          );
      return [
        for (final addon in group.addons)
          if (product.indexOfAddOn(addon.id) != null)
            Builder(builder: (context) {
              final int index = product.indexOfAddOn(addon.id)!;
              final bool selected = index < pp.addOnActiveList.length &&
                  pp.addOnActiveList[index];
              final int qty = index < pp.addOnQtyList.length
                  ? (pp.addOnQtyList[index] ?? 1)
                  : 1;
              final bool counter = selected && group.showsStepper(addon);
              return AddOnCapFade(
                blocked: pp.isAddOnBlocked(product, group, addon),
                child: _SheetOptionTile(
                  theme: theme,
                  u: u,
                  imageGrid: imageGrid,
                  image: imageOf(addon),
                  label: addon.name ?? '',
                  price: selected && isAddOnFree(pp, product, addon, qty)
                      ? complimentaryFreeLabel(context)
                      : _sheetPrice(context, addon.effectivePrice),
                  allergens: _optionAllergens(context, addon.allergens),
                  selected: selected,
                  quantity: counter ? qty : null,
                  canIncrement: pp.canAddMoreOfAddOn(index),
                  onIncrement: () => pp.setAddOnQuantity(true, index),
                  onDecrement: () {
                    if (qty > 1) {
                      pp.setAddOnQuantity(false, index);
                    } else {
                      _trackSheetAddOn(context, false, addon);
                      toggle(index);
                    }
                  },
                  onTap: () {
                    if (addon.isDefault) return;
                    _trackSheetAddOn(context, !selected, addon);
                    toggle(index);
                  },
                ),
              );
            }),
      ];
    }

    final bool large = page.step == _CustomizeStep.cupOrCan;
    return [
      for (final entry in page.variations)
        for (int i = 0; i < (entry.value.variationValues?.length ?? 0); i++)
          Builder(builder: (context) {
            final Variation v = entry.value;
            final VariationValue value = v.variationValues![i];
            final bool selected = pp.selectedVariations[entry.key][i] ?? false;
            void onTap() {
              if (large) {
                final auth =
                    Provider.of<KioskAuthProvider>(context, listen: false);
                KioskCustomizeAnalytics.instance.track(
                  KioskCustomizeEvent.cupOrCanSelected,
                  experience: auth.orderingExperience,
                  productId: product.id,
                  branchId: auth.branchId,
                  deviceId: auth.deviceId,
                  value: value.level?.trim() ?? '',
                );
              }
              pp.setCartVariationIndex(entry.key, i, product, v.isMultiSelect!);
              pp.checkIsRequiredSelected(
                index: entry.key,
                isMultiSelect: v.isMultiSelect!,
                variations: pp.selectedVariations[entry.key],
                min: v.min,
                max: v.max,
              );
            }

            final String label = (value.level ?? v.name ?? '').trim();
            if (large && showImages) {
              return _SheetImageCard(
                u: u,
                theme: theme,
                label: label,
                assetImage: _localVesselAsset(value.level?.trim() ?? ''),
                image: KioskProductImageHelper.optionCardImageUrl(
                  value: value,
                  productImageBaseUrl: splash.baseUrls?.productImageUrl,
                ),
                selected: selected,
                onTap: onTap,
              );
            }
            return _SheetOptionTile(
              u: u,
              theme: theme,
              imageGrid: imageGrid,
              image: showImages ? variationImage(value) : '',
              label: label,
              price: isOptionFree(pp, entry.key, v, i)
                  ? complimentaryFreeLabel(context)
                  : _sheetPrice(context, value.optionPrice ?? 0),
              allergens: _optionAllergens(context, value.allergens),
              selected: selected,
              onTap: onTap,
            );
          }),
    ];
  }

  /// Discs for one option tile, behind the same branch toggle as the header's.
  Set<KioskAllergen> _optionAllergens(
          BuildContext context, List<ProductTag> tags) =>
      Provider.of<KioskAuthProvider>(context, listen: false).allergenTagEnabled
          ? kioskTagAllergens(tags)
          : const {};

  /// Same `addon_selected` / `addon_deselected` event the shared add-on cards
  /// record (see [_GroupedAddOnCards._trackAddOn]).
  void _trackSheetAddOn(BuildContext context, bool nowSelected, AddOns addon) {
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
  }
}

// ---------------------------------------------------------------------------
// Chrome
// ---------------------------------------------------------------------------

class _SheetCloseButton extends StatelessWidget {
  final double u;
  final KioskCustomizeTheme theme;
  final VoidCallback onTap;
  const _SheetCloseButton(
      {required this.u, required this.theme, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final double d = KioskSheetSpacing.close * u;
    return KioskTap(
      onTap: onTap,
      child: Container(
        width: d,
        height: d,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
              color: theme.steps.bg ?? KioskColors.ink,
              width: KioskSheetSpacing.closeBorder * u),
        ),
        child: SvgPicture.asset(
          Images.kioskSheetClose,
          width: KioskSheetSpacing.closeIcon * u,
          height: KioskSheetSpacing.closeIcon * u,
          colorFilter: _tint(theme.steps.bg),
        ),
      ),
    );
  }
}

/// Numbered circles joined by lines, one per step the product actually has,
/// centred at any count. Done + current = filled; upcoming = outlined.
/// A completed step (not the current one) is tappable, as before.
class _SheetStepBar extends StatelessWidget {
  final double u;
  final KioskCustomizeTheme theme;
  final int count;
  final int current;
  final int furthest;
  final ValueChanged<int> onTap;
  const _SheetStepBar({
    required this.u,
    required this.theme,
    required this.count,
    required this.current,
    required this.furthest,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final double d = KioskSheetSpacing.step * u;
    final double gap = KioskSheetSpacing.stepGap * u;
    final Color ink = theme.steps.bg ?? KioskColors.ink;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (int i = 0; i < count; i++) ...[
          if (i > 0) ...[
            SizedBox(width: gap),
            Container(
              width: KioskSheetSpacing.stepLine * u,
              height: KioskSheetSpacing.stepLineHeight * u,
              color: ink,
            ),
            SizedBox(width: gap),
          ],
          Builder(builder: (context) {
            final bool filled = i <= current;
            final Widget circle = Container(
              width: d,
              height: d,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: filled ? ink : null,
                border: Border.all(
                    color: ink, width: KioskSheetSpacing.stepBorder * u),
              ),
              child: Text('${i + 1}',
                  maxLines: 1,
                  style: KioskTextStyles.stepNumber(u, filled: filled).copyWith(
                      color: filled ? theme.steps.text : theme.steps.bg)),
            );
            final bool tappable = i != current && i <= furthest;
            return tappable
                ? KioskTap(onTap: () => onTap(i), child: circle)
                : circle;
          }),
        ],
      ],
    );
  }
}

/// Photo slot (left) + name / allergen discs / description / price, the info
/// column centred vertically on the photo slot.
class _SheetProductHeader extends StatelessWidget {
  final double u;
  final KioskCustomizeTheme theme;
  final Product product;
  const _SheetProductHeader(
      {required this.u, required this.theme, required this.product});

  @override
  Widget build(BuildContext context) {
    final splash = Provider.of<SplashProvider>(context, listen: false);
    final KioskAuthProvider auth = context.watch<KioskAuthProvider>();
    final String description = kioskProductDescription(product);
    // The product's own allergens plus those of everything currently picked,
    // so the discs beside the name describe the drink as it will be made.
    final ProductProvider picks = context.watch<ProductProvider>();
    final Set<KioskAllergen> contained = {
      ...kioskProductAllergens(product),
      ..._selectedOptionAllergens(product, picks),
    };
    final List<KioskAllergen> allergens = auth.allergenTagEnabled
        ? KioskAllergen.values.where(contained.contains).toList()
        : const [];
    final double price = product.price ?? 0;

    return Positioned(
      left: 0,
      right: 0,
      top: KioskSheetSpacing.photoTop * u,
      height: KioskSheetSpacing.photoHeight * u,
      child: Stack(
        children: [
          if (auth.showImages)
            Positioned(
              left: KioskSheetSpacing.photoLeft * u,
              top: 0,
              width: KioskSheetSpacing.photoWidth * u,
              height: KioskSheetSpacing.photoHeight * u,
              child: KioskTrimmedImage(
                image: '${splash.baseUrls?.productImageUrl}/${product.image}',
                filterQuality: FilterQuality.high,
                loading: const SizedBox.shrink(),
                fallback: const SizedBox.shrink(),
              ),
            ),
          Positioned(
            left: KioskSheetSpacing.infoLeft * u,
            right: KioskSheetSpacing.inset * u,
            top: 0,
            bottom: 0,
            child: _fitThemed(
              [theme.name, theme.description, theme.price],
              alignment: Alignment.centerLeft,
              child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: theme.name.block(Text(product.name ?? '',
                            maxLines: 1,
                            softWrap: false,
                            style: theme.name.over(KioskTextStyles.sheetName(u),
                                KioskCustomizeTheme.nameSize))),
                      ),
                    ),
                    if (allergens.isNotEmpty) ...[
                      SizedBox(width: KioskSheetSpacing.nameBadgeGap * u),
                      KioskTap(
                        onTap: () =>
                            showKioskAllergenInfo(context, allergens.toSet()),
                        child: _SheetAllergenDiscs(
                          allergens: allergens,
                          size: KioskSheetSpacing.headerBadge * u,
                          glyph: KioskSheetSpacing.headerBadgeGlyph * u,
                          gap: KioskSheetSpacing.headerBadgeGap * u,
                        ),
                      ),
                    ],
                  ],
                ),
                if (description.isNotEmpty) ...[
                  SizedBox(height: KioskSheetSpacing.infoGap * u),
                  theme.description.block(Text(description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.description.over(
                          KioskTextStyles.sheetDescription(u),
                          KioskCustomizeTheme.descriptionSize))),
                ],
                if (price > 0) ...[
                  SizedBox(height: KioskSheetSpacing.infoGap * u),
                  theme.price.block(Text(
                      PriceConverterHelper.convertPrice(
                        price,
                        discount: product.discount,
                        discountType: product.discountType,
                      ),
                      maxLines: 1,
                      style: theme.price.over(KioskTextStyles.sheetPrice(u),
                          KioskCustomizeTheme.priceSize))),
                ],
              ],
            ),
            ),
          ),
        ],
      ),
    );
  }
}

Set<KioskAllergen> _selectedOptionAllergens(
    Product product, ProductProvider picks) {
  final List<ProductTag> tags = [];
  final List<Variation> variations =
      ProductHelper.effectiveVariations(product) ?? const [];
  for (int g = 0;
      g < variations.length && g < picks.selectedVariations.length;
      g++) {
    final List<VariationValue> values =
        variations[g].variationValues ?? const [];
    for (int i = 0;
        i < values.length && i < picks.selectedVariations[g].length;
        i++) {
      if (picks.selectedVariations[g][i] == true) {
        tags.addAll(values[i].allergens);
      }
    }
  }
  final List<AddOns> addOns = product.addOns ?? const [];
  for (int i = 0; i < addOns.length && i < picks.addOnActiveList.length; i++) {
    if (picks.addOnActiveList[i]) tags.addAll(addOns[i].allergens);
  }
  return kioskTagAllergens(tags);
}

/// Flat allergen discs (no shadow), as Figma draws them in the sheet.
class _SheetAllergenDiscs extends StatelessWidget {
  final List<KioskAllergen> allergens;
  final double size;
  final double glyph;
  final double gap;
  const _SheetAllergenDiscs({
    required this.allergens,
    required this.size,
    required this.glyph,
    required this.gap,
  });

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 0; i < allergens.length; i++)
            Container(
              width: size,
              height: size,
              margin: EdgeInsets.only(left: i == 0 ? 0 : gap),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: allergens[i].swatch, shape: BoxShape.circle),
              child: SvgPicture.asset(allergens[i].icon,
                  width: glyph, height: glyph),
            ),
        ],
      );
}

class _SheetQuestion {
  final String title;
  final bool required;
  final String helper;
  const _SheetQuestion(
      {required this.title, required this.required, required this.helper});
}

/// Question + OPTIONAL/REQUIRED pill, then the helper line. Fixed 96 + 14 + 60
/// rows (Figma 2660:1259), so the grid always starts at the same y.
class _SheetQuestionBlock extends StatelessWidget {
  final double u;
  final KioskCustomizeTheme theme;
  final _SheetQuestion question;
  const _SheetQuestionBlock(
      {required this.u, required this.theme, required this.question});

  static const double _row = 96;
  static const double _helper = 60;
  static const double height =
      _row + KioskSheetSpacing.questionHelperGap + _helper;

  // A theme size larger than the built-in one needs a taller row; the same
  // line-height the two rows were drawn with (96 / 80 and 60 / 50).
  static double _rowFor(KioskCustomizeTheme t) => math.max(
      t.title.sizeOr(0) * 1.2,
      math.max(
          _row,
          t.badge?.size == null
              ? 0
              : t.badge.sizeOr(0) * 1.2 +
                  2 *
                      (KioskSheetSpacing.pillPadV +
                          KioskSheetSpacing.pillBorder)));
  static double _helperFor(KioskCustomizeTheme t) =>
      math.max(_helper, t.helper.sizeOr(0) * 1.2);

  /// Figma px this block is taller than the design's, 0 without theme sizes.
  static double extra(KioskCustomizeTheme t) =>
      _rowFor(t) - _row + _helperFor(t) - _helper;

  @override
  Widget build(BuildContext context) {
    final String pill = question.required
        ? kioskTranslate(context, 'required', 'Required')
        : kioskTranslate(context, 'optional', 'Optional');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: _rowFor(theme) * u,
          child: Row(
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: theme.title.block(Text(question.title,
                      maxLines: 1,
                      softWrap: false,
                      style: theme.title.over(KioskTextStyles.question(u),
                          KioskCustomizeTheme.titleSize))),
                ),
              ),
              SizedBox(width: KioskSheetSpacing.questionPillGap * u),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: KioskSheetSpacing.pillPadH * u,
                  vertical: KioskSheetSpacing.pillPadV * u,
                ),
                decoration: BoxDecoration(
                  color: theme.badge?.bg,
                  borderRadius:
                      BorderRadius.circular(KioskSheetSpacing.pillRadius * u),
                  border: Border.all(
                      color: theme.badge?.color ?? KioskColors.ink,
                      width: KioskSheetSpacing.pillBorder * u),
                ),
                child: Text(pill.toUpperCase(),
                    maxLines: 1,
                    style: theme.badge.over(KioskTextStyles.requirementPill(u),
                        KioskCustomizeTheme.badgeSize)),
              ),
            ],
          ),
        ),
        SizedBox(height: KioskSheetSpacing.questionHelperGap * u),
        SizedBox(
          height: _helperFor(theme) * u,
          child: Align(
            alignment: Alignment.centerLeft,
            child: theme.helper.block(Text(question.helper,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.helper.over(KioskTextStyles.helper(u),
                    KioskCustomizeTheme.helperSize))),
          ),
        ),
      ],
    );
  }
}

/// Figma `choice-tile` (2305:14488) as drawn in the sheet (2660:1294): a
/// 168 thumb (filled = cream + #CCC4B0 outline, empty = dashed "+"), a
/// two-line caption, the × chip top-right and the qty badge bottom-right.
/// Tiles overlap by 26.25, as the Figma row does.
class _SheetChoiceTile extends StatelessWidget {
  final double u;
  final KioskCustomizeTheme theme;
  final _ChoiceEntry entry;
  const _SheetChoiceTile(
      {required this.u, required this.theme, required this.entry});

  @override
  Widget build(BuildContext context) {
    final double thumb = KioskSheetSpacing.choiceThumb * u;
    final BorderRadius radius =
        BorderRadius.circular(KioskSheetSpacing.choiceThumbRadius * u);
    final bool filled = entry.filled;
    const double removeLeft =
        (KioskSheetSpacing.choiceTileWidth - KioskSheetSpacing.choiceThumb) /
                2 +
            KioskSheetSpacing.choiceRemoveLeft;
    const double removeTop =
        KioskSheetSpacing.choicePadTop + KioskSheetSpacing.choiceRemoveTop;

    Widget chip(double size, Widget child) => Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: theme.choices.bg ?? KioskColors.card,
            shape: BoxShape.circle,
            border: Border.all(
                color: KioskColors.choiceBorder,
                width: KioskSheetSpacing.choiceThumbBorder * u),
          ),
          child: child,
        );

    final Widget thumbBox = entry.isOverflow
        ? Container(
            width: thumb,
            height: thumb,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: theme.choices.bg ?? KioskColors.card,
              borderRadius: radius,
              border: Border.all(
                  color: KioskColors.choiceBorder,
                  width: KioskSheetSpacing.choiceThumbBorder * u),
            ),
            child: Text(entry.overflowText ?? '',
                maxLines: 1,
                style: KioskTextStyles.choiceMore(u)
                    .copyWith(color: theme.choices.text)),
          )
        : filled
            ? Container(
                width: thumb,
                height: thumb,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: theme.choices.bg ?? KioskColors.card,
                  borderRadius: radius,
                  border: Border.all(
                      color: KioskColors.choiceBorder,
                      width: KioskSheetSpacing.choiceThumbBorder * u),
                ),
                child: SizedBox(
                  width: KioskSheetSpacing.choiceImage * u,
                  height: KioskSheetSpacing.choiceImage * u,
                  child: (entry.image ?? '').isNotEmpty
                      ? _OptionImageSlot(
                          image: entry.image!, fit: BoxFit.contain)
                      : null,
                ),
              )
            : Container(
                width: thumb,
                height: thumb,
                alignment: Alignment.center,
                foregroundDecoration: _DashedBorderDecoration(
                  color: theme.choices.text ?? KioskColors.choiceEmpty,
                  strokeWidth: KioskSheetSpacing.choiceDashBorder * u,
                  radius: KioskSheetSpacing.choiceThumbRadius * u,
                ),
                child: Text('+',
                    style: KioskTextStyles.choicePlus(u)
                        .copyWith(color: theme.choices.text)),
              );

    return SizedBox(
      width: (KioskSheetSpacing.choiceTileWidth -
              KioskSheetSpacing.choiceOverlap) *
          u,
      height: (KioskSheetSpacing.choicePadTop +
              KioskSheetSpacing.choiceThumb +
              KioskSheetSpacing.choiceLabelGap +
              KioskSheetSpacing.choiceLabelHeight) *
          u,
      child: OverflowBox(
        alignment: Alignment.topLeft,
        minWidth: KioskSheetSpacing.choiceTileWidth * u,
        maxWidth: KioskSheetSpacing.choiceTileWidth * u,
        // The × overhangs the thumbnail, so it is laid out against the whole
        // tile: Flutter drops taps outside a parent's box, and those fell
        // through to the tile and jumped to another step.
        child: Stack(
          children: [
            KioskTap(
              onTap: entry.onTap,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                    KioskSheetSpacing.choicePadH * u,
                    KioskSheetSpacing.choicePadTop * u,
                    KioskSheetSpacing.choicePadH * u,
                    0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: thumb,
                      height: thumb,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          thumbBox,
                          if (filled && entry.quantity > 1)
                            Positioned(
                              left: KioskSheetSpacing.choiceQtyLeft * u,
                              top: KioskSheetSpacing.choiceQtyTop * u,
                              child: chip(
                                KioskSheetSpacing.choiceQty * u,
                                Text('${entry.quantity}',
                                    maxLines: 1,
                                    style: KioskTextStyles.choiceQty(u)
                                        .copyWith(color: theme.choices.text)),
                              ),
                            ),
                        ],
                      ),
                    ),
                    SizedBox(height: KioskSheetSpacing.choiceLabelGap * u),
                    SizedBox(
                      height: KioskSheetSpacing.choiceLabelHeight * u,
                      child: Text(
                        entry.label.toUpperCase(),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: KioskTextStyles.choiceLabel(u,
                                filled: filled || entry.isOverflow)
                            .copyWith(color: theme.choices.text),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (filled && entry.onRemove != null)
              Positioned(
                key: const ValueKey('sheet-choice-remove'),
                left: (removeLeft - KioskSheetSpacing.choiceRemoveHitSlop) * u,
                top: 0,
                child: KioskTap(
                  onTap: entry.onRemove,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                        KioskSheetSpacing.choiceRemoveHitSlop * u,
                        removeTop * u,
                        KioskSheetSpacing.choiceRemoveHitSlop * u,
                        KioskSheetSpacing.choiceRemoveHitSlop * u),
                    child: chip(
                      KioskSheetSpacing.choiceRemove * u,
                      SvgPicture.asset(Images.kioskSheetChipX,
                          width: KioskSheetSpacing.choiceRemoveIcon * u,
                          height: KioskSheetSpacing.choiceRemoveIcon * u,
                          colorFilter: _tint(theme.choices.text)),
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

// ---------------------------------------------------------------------------
// Option tiles
// ---------------------------------------------------------------------------

/// One option in the sheet grid, in one of the two Figma grids. The GROUP
/// picks the variant ([image] grid when any option in it has art):
/// - text grid  (2660:1307 / 2675:4039): 772x330, label + price centred,
///   allergen discs 64 at y=212, −/+ zones 110 with centred signs;
/// - image grid (2675:3799): 572x420, photo 300x190 at (136,20), text block
///   from y=214 (label 40 / price / 56 discs, gap 6), −/+ zones 120 with signs
///   32 from the edges.
/// Count badge (64, top -18, right -12) and borders are shared.
class _SheetOptionTile extends StatelessWidget {
  final double u;
  final KioskCustomizeTheme theme;
  final bool imageGrid;

  /// Resolved option art ('' = none). In the image grid an option without
  /// art, or whose file fails, keeps a blank card-coloured photo area.
  final String image;
  final String label;
  final String price;
  final bool selected;
  final int? quantity;
  final Set<KioskAllergen> allergens;
  final VoidCallback onTap;
  final VoidCallback? onIncrement;
  final VoidCallback? onDecrement;

  /// False once the add-on holds its Max qty: the + is shown faded.
  final bool canIncrement;
  const _SheetOptionTile({
    required this.u,
    required this.theme,
    required this.imageGrid,
    required this.label,
    required this.price,
    required this.selected,
    required this.onTap,
    this.image = '',
    this.quantity,
    this.allergens = const {},
    this.onIncrement,
    this.onDecrement,
    this.canIncrement = true,
  });

  @override
  Widget build(BuildContext context) {
    final double w = (imageGrid
            ? KioskSheetSpacing.imageTileWidth
            : KioskSheetSpacing.tileWidth) *
        u;
    final double h = (imageGrid
            ? KioskSheetSpacing.imageTileHeight
            : KioskSheetSpacing.tileHeight) *
        u;
    final List<KioskAllergen> discs =
        KioskAllergen.values.where(allergens.contains).toList();
    final bool counter = quantity != null;
    final Color? marks = theme.optionSelected.text;
    final TextStyle labelStyle = theme.optionName.over(
        imageGrid
            ? KioskTextStyles.imageOptionLabel(u)
            : KioskTextStyles.optionLabel(u),
        // The photo card's smaller label keeps its ratio to the text card's.
        KioskCustomizeTheme.optionNameSize);
    final TextStyle priceStyle = theme.optionPrice.over(
        KioskTextStyles.optionPrice(u), KioskCustomizeTheme.optionPriceSize);
    // The glyph nudge was measured for the built-in font only.
    final double labelShift = theme.optionName?.font != null
        ? 0
        : KioskSheetSpacing.loewGlyphShiftEm * labelStyle.fontSize!;
    final double priceShift = theme.optionPrice?.font != null
        ? 0
        : KioskSheetSpacing.swissGlyphShiftEm * priceStyle.fontSize!;
    // A name that wraps, over a tile carrying discs, needs the text block moved
    // up to clear them. One-line tiles keep the Figma positions.
    bool wraps(TextStyle style, double padH) {
      if (discs.isEmpty) return false;
      final TextPainter painter = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout(maxWidth: w - 2 * padH * u);
      final bool result = painter.didExceedMaxLines;
      painter.dispose();
      return result;
    }

    final bool tightImage = imageGrid &&
        wraps(labelStyle, KioskSheetSpacing.imageTextPadH);
    final bool tightText = !imageGrid &&
        wraps(labelStyle, KioskSheetSpacing.tilePadH);
    final double zoneW = (imageGrid
            ? KioskSheetSpacing.imageCounterZone
            : KioskSheetSpacing.tileCounterZone) *
        u;

    Widget zone(String asset, VoidCallback? onTap,
            {required bool left, bool faded = false}) =>
        Positioned(
          left: left ? 0 : null,
          right: left ? null : 0,
          top: 0,
          bottom: 0,
          width: zoneW,
          child: AddOnPlusFade(
            canIncrement: !faded,
            child: KioskTap(
              onTap: onTap,
              child: Align(
                alignment: imageGrid
                    ? (left ? Alignment.centerLeft : Alignment.centerRight)
                    : Alignment.center,
                child: Padding(
                  padding: imageGrid
                      ? EdgeInsets.symmetric(
                          horizontal: KioskSheetSpacing.imageSignInset * u)
                      : EdgeInsets.zero,
                  child: SvgPicture.asset(asset,
                      width: KioskSheetSpacing.tileSign * u,
                      height: KioskSheetSpacing.tileSign * u,
                      colorFilter: _tint(marks)),
                ),
              ),
            ),
          ),
        );

    final Widget priceRow = SizedBox(
      height: math.max(KioskSheetSpacing.tilePriceRow,
              theme.optionPrice.sizeOr(0) * 1.2) *
          u,
      child: Center(
        child: theme.optionPrice.block(Transform.translate(
          offset: Offset(0, priceShift),
          child: Text(price, maxLines: 1, style: priceStyle),
        )),
      ),
    );

    final List<Widget> content = imageGrid
        ? [
            Positioned(
              left: KioskSheetSpacing.imagePhotoLeft * u,
              top: KioskSheetSpacing.imagePhotoTop * u,
              width: KioskSheetSpacing.imagePhotoWidth * u,
              height: KioskSheetSpacing.imagePhotoHeight * u,
              child: image.isEmpty
                  ? const SizedBox.shrink()
                  : CustomImageWidget(
                      image: image,
                      width: KioskSheetSpacing.imagePhotoWidth * u,
                      height: KioskSheetSpacing.imagePhotoHeight * u,
                      fit: BoxFit.contain,
                      emptyWhenMissing: true,
                      filterQuality: FilterQuality.high,
                      loading: const SizedBox.shrink(),
                      fallback: const SizedBox.shrink(),
                    ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: KioskSheetSpacing.imageTextTop * u,
              bottom: 0,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  KioskSheetSpacing.imageTextPadH * u,
                  tightImage ? 0 : KioskSheetSpacing.imageTextPadTop * u,
                  KioskSheetSpacing.imageTextPadH * u,
                  0,
                ),
                child: _fitThemed(
                  [theme.optionName, theme.optionPrice],
                  alignment: Alignment.topCenter,
                  child: Column(
                  children: [
                    theme.optionName.block(Transform.translate(
                      offset: Offset(0, labelShift),
                      child: Text(label,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: labelStyle),
                    )),
                    SizedBox(height: KioskSheetSpacing.imageTextGap * u),
                    priceRow,
                    if (discs.isNotEmpty) ...[
                      SizedBox(height: KioskSheetSpacing.imageTextGap * u),
                      _SheetAllergenDiscs(
                        allergens: discs,
                        size: KioskSheetSpacing.imageAllergen * u,
                        glyph: KioskSheetSpacing.imageAllergenGlyph * u,
                        gap: KioskSheetSpacing.tileAllergenGap * u,
                      ),
                    ],
                  ],
                ),
                ),
              ),
            ),
          ]
        : [
            Positioned.fill(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  KioskSheetSpacing.tilePadH * u,
                  0,
                  KioskSheetSpacing.tilePadH * u,
                  (tightText
                          ? KioskSheetSpacing.tileHeight -
                              KioskSheetSpacing.tileAllergenTop
                          : KioskSheetSpacing.tilePadBottom) *
                      u,
                ),
                child: _fitThemed(
                  [theme.optionName, theme.optionPrice],
                  child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    theme.optionName.block(Transform.translate(
                      offset: Offset(0, labelShift),
                      child: Text(label,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: labelStyle),
                    )),
                    SizedBox(height: KioskSheetSpacing.tileTextGap * u),
                    priceRow,
                  ],
                ),
                ),
              ),
            ),
            if (discs.isNotEmpty)
              Positioned(
                left: 0,
                right: 0,
                top: KioskSheetSpacing.tileAllergenTop * u,
                height: KioskSheetSpacing.tileAllergen * u,
                child: Center(
                  child: _SheetAllergenDiscs(
                    allergens: discs,
                    size: KioskSheetSpacing.tileAllergen * u,
                    glyph: KioskSheetSpacing.tileAllergenGlyph * u,
                    gap: KioskSheetSpacing.tileAllergenGap * u,
                  ),
                ),
              ),
          ];

    return SizedBox(
      width: w,
      height: h,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: KioskTap(
              onTap: onTap,
              child: AnimatedContainer(
                duration: _kSheetPickDuration,
                curve: Curves.easeOut,
                decoration: BoxDecoration(
                  color: theme.cardBg(selected: selected) ?? KioskColors.card,
                  borderRadius:
                      BorderRadius.circular(KioskSheetSpacing.tileRadius * u),
                  // Figma strokes these tiles OUTSIDE the 772x330 / 572x420
                  // box, so content positions are from the box edge.
                  border: Border.all(
                    color: selected
                        ? (marks ?? KioskColors.ink)
                        : KioskColors.cardBorder,
                    width: (selected
                            ? KioskSheetSpacing.tileBorderSelected
                            : KioskSheetSpacing.tileBorder) *
                        u,
                    strokeAlign: BorderSide.strokeAlignOutside,
                  ),
                ),
                child: ClipRRect(
                  borderRadius:
                      BorderRadius.circular(KioskSheetSpacing.tileRadius * u),
                  child: Stack(children: content),
                ),
              ),
            ),
          ),
          if (counter) ...[
            zone(Images.kioskSheetMinus, onDecrement, left: true),
            zone(Images.kioskSheetPlus, onIncrement,
                left: false, faded: !canIncrement),
          ],
          Positioned(
            top: KioskSheetSpacing.tileQtyBadgeTop * u,
            right: KioskSheetSpacing.tileQtyBadgeRight * u,
            child: IgnorePointer(
              child: AnimatedSwitcher(
                duration: _kSheetPickDuration,
                transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(scale: animation, child: child)),
                child: !counter
                    ? const SizedBox.shrink()
                    : Container(
                        width: KioskSheetSpacing.tileQtyBadge * u,
                        height: KioskSheetSpacing.tileQtyBadge * u,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                            color: marks ?? KioskColors.ink,
                            shape: BoxShape.circle),
                        child: Text('$quantity',
                            maxLines: 1,
                            // Numbered in the card's colour, so it stays
                            // readable on whatever the marks are set to.
                            style: KioskTextStyles.optionQty(u).copyWith(
                                color: theme.cardBg(selected: true))),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Figma `option/Cup` / `option/Can`: 1172x860, photo 500x600 over the label,
/// radio top-right.
class _SheetImageCard extends StatelessWidget {
  final double u;
  final KioskCustomizeTheme theme;
  final String label;
  final String? assetImage;
  final String image;
  final bool selected;
  final VoidCallback onTap;
  const _SheetImageCard({
    required this.u,
    required this.theme,
    required this.label,
    required this.assetImage,
    required this.image,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final double radio = KioskSheetSpacing.radio * u;
    return KioskTap(
      onTap: onTap,
      child: Container(
        width: KioskSheetSpacing.cardWidth * u,
        height: KioskSheetSpacing.cardHeight * u,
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
          ),
        ),
        child: Stack(
          children: [
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: KioskSheetSpacing.cardPhotoWidth * u,
                    height: KioskSheetSpacing.cardPhotoHeight * u,
                    child: _VesselImage(assetImage: assetImage, image: image),
                  ),
                  SizedBox(height: KioskSheetSpacing.cardLabelGap * u),
                  _capThemed(
                    theme.optionName,
                    // What the card has left under the photo.
                    maxHeight: (KioskSheetSpacing.cardHeight -
                            KioskSheetSpacing.cardPhotoHeight -
                            KioskSheetSpacing.cardLabelGap -
                            2 * KioskSheetSpacing.tileBorderSelected) *
                        u,
                    child: theme.optionName.block(Text(label,
                        maxLines: 1,
                        style: theme.optionName.over(
                            KioskTextStyles.cardLabel(u),
                            KioskCustomizeTheme.optionNameSize))),
                  ),
                ],
              ),
            ),
            Positioned(
              top: KioskSheetSpacing.radioInset * u,
              right: KioskSheetSpacing.radioInset * u,
              child: SvgPicture.asset(
                selected ? Images.kioskSheetRadioOn : Images.kioskSheetRadioOff,
                width: radio,
                height: radio,
                colorFilter:
                    selected ? _tint(theme.optionSelected.text) : null,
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

class _SheetFooter extends StatelessWidget {
  final double u;
  final KioskCustomizeTheme theme;
  final Product product;
  final bool isLastStep;
  final bool canAdvance;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onAddToCart;
  const _SheetFooter({
    required this.u,
    required this.theme,
    required this.product,
    required this.isLastStep,
    required this.canAdvance,
    required this.onPrevious,
    required this.onNext,
    required this.onAddToCart,
  });

  @override
  Widget build(BuildContext context) {
    final double total = kioskLineTotal(buildKioskCartModel(context, product));
    final String verb = isLastStep
        ? (getTranslated('add_to_cart', context)?.toUpperCase() ??
            'ADD TO CART')
        : (getTranslated('next', context)?.toUpperCase() ?? 'NEXT');
    final String primary = '$verb ${PriceConverterHelper.convertPrice(total)}';
    final BorderRadius radius =
        BorderRadius.circular(KioskSheetSpacing.buttonRadius * u);
    final double h = KioskSheetSpacing.buttonHeight * u;

    return ColoredBox(
      color: theme.screenBg ?? KioskColors.cream,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          KioskSheetSpacing.inset * u,
          KioskSheetSpacing.footerButtonTop * u,
          KioskSheetSpacing.inset * u,
          0,
        ),
        child: Align(
          alignment: Alignment.topCenter,
          child: Row(
            children: [
              Expanded(
                child: KioskTap(
                  onTap: onPrevious,
                  child: Container(
                    height: h,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: theme.secondary?.bg,
                      borderRadius: radius,
                      border: Border.all(
                          color: theme.secondary?.color ?? KioskColors.ink,
                          width: KioskSheetSpacing.previousBorder * u),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        kioskTranslate(context, 'previous', 'Previous')
                            .toUpperCase(),
                        maxLines: 1,
                        style: theme.secondary.over(KioskTextStyles.previous(u),
                            KioskCustomizeTheme.buttonSize),
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(width: KioskSheetSpacing.buttonGap * u),
              Expanded(
                child: KioskTap(
                  onTap:
                      canAdvance ? (isLastStep ? onAddToCart : onNext) : null,
                  child: Container(
                    height: h,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: canAdvance
                          ? (theme.primary?.bg ?? KioskColors.ink)
                          : (theme.primary?.bg?.withValues(
                                  alpha: KioskColors.primaryDisabled.a) ??
                              KioskColors.primaryDisabled),
                      borderRadius: radius,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(primary,
                          maxLines: 1,
                          style: theme.primary.over(KioskTextStyles.primary(u),
                              KioskCustomizeTheme.buttonSize)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
