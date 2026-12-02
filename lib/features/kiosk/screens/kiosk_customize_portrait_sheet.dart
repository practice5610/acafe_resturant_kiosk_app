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

extension _PortraitSheetBuild on _KioskProductCustomizeStepScreenState {
  Widget _buildPortraitSheet(BuildContext context) {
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
                      color: KioskColors.cream,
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
                            onTap: () => KioskNavigationHelper.popOrNavigate(
                              context,
                              fallback: RouterHelper.getKioskMenuRoute,
                            ),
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
                        _SheetProductHeader(u: u, product: product),
                        Positioned(
                          left: KioskSheetSpacing.choicesLeft * u,
                          right: 0,
                          top: KioskSheetSpacing.choicesTop * u,
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: _YourChoicesRow(
                              s: u * KioskSheetSpacing.choiceTileScale,
                              sheetTile: (entry) =>
                                  _SheetChoiceTile(u: u, entry: entry),
                              steps: _steps,
                              currentStep: _stepIndex.value,
                              sections: _sections,
                              product: product,
                              productProvider: productProvider,
                              onStepTap: _goToStep,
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
                                  child: _sheetStepBody(
                                      context, u, page, productProvider),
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
    final int columns =
        (large ? KioskSheetSpacing.cardColumns : KioskSheetSpacing.tileColumns)
            .toInt();
    final int rows = (opts.count / columns).ceil();
    final double tile =
        large ? KioskSheetSpacing.cardHeight : _sheetTileHeight(context, page);
    return rows * tile + (rows - 1) * KioskSheetSpacing.gridGap;
  }

  /// Compact tile height for [page]: the 2660 text tile (330), or the image
  /// variant's height when ANY option in the group has art, so a mixed group
  /// keeps one row height. Failed loads keep the height (no layout jump).
  double _sheetTileHeight(BuildContext context, _StepPage page) {
    if (!context.read<KioskAuthProvider>().showImages) {
      return KioskSheetSpacing.tileHeight;
    }
    final splash = Provider.of<SplashProvider>(context, listen: false);
    final bool any = page.addOnGroup != null
        ? page.addOnGroup!.addons.any((a) =>
            product.indexOfAddOn(a.id) != null &&
            _choiceImageUrl(_addonImageUrl(context, a)).isNotEmpty)
        : page.variations.any((e) => (e.value.variationValues ?? []).any(
            (v) => _choiceImageUrl(KioskProductImageHelper.optionCardImageUrl(
                  value: v,
                  productImageBaseUrl: splash.baseUrls?.productImageUrl,
                )).isNotEmpty));
    return any
        ? KioskSheetSpacing.tileImageVariantHeight
        : KioskSheetSpacing.tileHeight;
  }

  /// Question block + option grid for one group.
  Widget _sheetStepBody(BuildContext context, double u, _StepPage page,
      ProductProvider productProvider) {
    final _SheetQuestion q = _sheetQuestion(context, page);
    final bool showImages = context.watch<KioskAuthProvider>().showImages;
    final List<Widget> tiles =
        _sheetTiles(context, u, page, productProvider, showImages: showImages);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SheetQuestionBlock(u: u, question: q),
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
        helper: _sheetHelper(context,
            single: group.isSingle, required: group.isRequired, max: group.max),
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
      helper: _sheetHelper(context,
          single: v.isMultiSelect != true, required: required, max: v.max),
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

  List<Widget> _sheetTiles(
      BuildContext context, double u, _StepPage page, ProductProvider pp,
      {required bool showImages}) {
    final splash = Provider.of<SplashProvider>(context, listen: false);
    final AddOnGroup? group = page.addOnGroup;
    final double rowHeight = _sheetTileHeight(context, page);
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
              final bool counter =
                  selected && !group.isSingle && !addon.isDefault;
              return _SheetOptionTile(
                u: u,
                height: rowHeight,
                image: imageOf(addon),
                label: addon.name ?? '',
                price: _sheetPrice(context, addon.effectivePrice),
                // Options carry no allergen data in the payload yet; the
                // row renders as soon as they do.
                allergens: const {},
                selected: selected,
                quantity: counter ? qty : null,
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
                  if (selected && !group.isSingle) return;
                  _trackSheetAddOn(context, !selected, addon);
                  toggle(index);
                },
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
              height: rowHeight,
              image: showImages ? variationImage(value) : '',
              label: label,
              price: _sheetPrice(context, value.optionPrice ?? 0),
              allergens: const {},
              selected: selected,
              onTap: onTap,
            );
          }),
    ];
  }

  String _sheetPrice(BuildContext context, double delta) => delta > 0
      ? '+ ${PriceConverterHelper.convertPrice(delta)}'
      : kioskTranslate(context, 'included', 'Included');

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
  final VoidCallback onTap;
  const _SheetCloseButton({required this.u, required this.onTap});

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
              color: KioskColors.ink, width: KioskSheetSpacing.closeBorder * u),
        ),
        child: SvgPicture.asset(
          Images.kioskSheetClose,
          width: KioskSheetSpacing.closeIcon * u,
          height: KioskSheetSpacing.closeIcon * u,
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
  final int count;
  final int current;
  final int furthest;
  final ValueChanged<int> onTap;
  const _SheetStepBar({
    required this.u,
    required this.count,
    required this.current,
    required this.furthest,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final double d = KioskSheetSpacing.step * u;
    final double gap = KioskSheetSpacing.stepGap * u;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (int i = 0; i < count; i++) ...[
          if (i > 0) ...[
            SizedBox(width: gap),
            Container(
              width: KioskSheetSpacing.stepLine * u,
              height: KioskSheetSpacing.stepLineHeight * u,
              color: KioskColors.ink,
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
                color: filled ? KioskColors.ink : null,
                border: Border.all(
                    color: KioskColors.ink,
                    width: KioskSheetSpacing.stepBorder * u),
              ),
              child: Text('${i + 1}',
                  maxLines: 1,
                  style: KioskTextStyles.stepNumber(u, filled: filled)),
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
  final Product product;
  const _SheetProductHeader({required this.u, required this.product});

  @override
  Widget build(BuildContext context) {
    final splash = Provider.of<SplashProvider>(context, listen: false);
    final KioskAuthProvider auth = context.watch<KioskAuthProvider>();
    final String description = kioskProductDescription(product);
    final List<KioskAllergen> allergens = auth.allergenTagEnabled
        ? KioskAllergen.values
            .where(kioskProductAllergens(product).contains)
            .toList()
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
                        child: Text(product.name ?? '',
                            maxLines: 1,
                            softWrap: false,
                            style: KioskTextStyles.sheetName(u)),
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
                  Text(description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: KioskTextStyles.sheetDescription(u)),
                ],
                if (price > 0) ...[
                  SizedBox(height: KioskSheetSpacing.infoGap * u),
                  Text(PriceConverterHelper.convertPrice(price),
                      maxLines: 1, style: KioskTextStyles.sheetPrice(u)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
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
  final _SheetQuestion question;
  const _SheetQuestionBlock({required this.u, required this.question});

  static const double _row = 96;
  static const double _helper = 60;
  static const double height =
      _row + KioskSheetSpacing.questionHelperGap + _helper;

  @override
  Widget build(BuildContext context) {
    final String pill = question.required
        ? kioskTranslate(context, 'required', 'Required')
        : kioskTranslate(context, 'optional', 'Optional');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: _row * u,
          child: Row(
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(question.title,
                      maxLines: 1,
                      softWrap: false,
                      style: KioskTextStyles.question(u)),
                ),
              ),
              SizedBox(width: KioskSheetSpacing.questionPillGap * u),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: KioskSheetSpacing.pillPadH * u,
                  vertical: KioskSheetSpacing.pillPadV * u,
                ),
                decoration: BoxDecoration(
                  borderRadius:
                      BorderRadius.circular(KioskSheetSpacing.pillRadius * u),
                  border: Border.all(
                      color: KioskColors.ink,
                      width: KioskSheetSpacing.pillBorder * u),
                ),
                child: Text(pill.toUpperCase(),
                    maxLines: 1, style: KioskTextStyles.requirementPill(u)),
              ),
            ],
          ),
        ),
        SizedBox(height: KioskSheetSpacing.questionHelperGap * u),
        SizedBox(
          height: _helper * u,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(question.helper,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KioskTextStyles.helper(u)),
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
  final _ChoiceEntry entry;
  const _SheetChoiceTile({required this.u, required this.entry});

  @override
  Widget build(BuildContext context) {
    final double thumb = KioskSheetSpacing.choiceThumb * u;
    final BorderRadius radius =
        BorderRadius.circular(KioskSheetSpacing.choiceThumbRadius * u);
    final bool filled = entry.filled;

    Widget chip(double size, Widget child) => Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: KioskColors.card,
            shape: BoxShape.circle,
            border: Border.all(
                color: KioskColors.choiceBorder,
                width: KioskSheetSpacing.choiceThumbBorder * u),
          ),
          child: child,
        );

    final Widget thumbBox = filled
        ? Container(
            width: thumb,
            height: thumb,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: KioskColors.card,
              borderRadius: radius,
              border: Border.all(
                  color: KioskColors.choiceBorder,
                  width: KioskSheetSpacing.choiceThumbBorder * u),
            ),
            child: SizedBox(
              width: KioskSheetSpacing.choiceImage * u,
              height: KioskSheetSpacing.choiceImage * u,
              child: (entry.image ?? '').isNotEmpty
                  ? _OptionImageSlot(image: entry.image!, fit: BoxFit.contain)
                  : null,
            ),
          )
        : Container(
            width: thumb,
            height: thumb,
            alignment: Alignment.center,
            foregroundDecoration: _DashedBorderDecoration(
              color: KioskColors.choiceEmpty,
              strokeWidth: KioskSheetSpacing.choiceDashBorder * u,
              radius: KioskSheetSpacing.choiceThumbRadius * u,
            ),
            child: Text('+', style: KioskTextStyles.choicePlus(u)),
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
        child: KioskTap(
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
                      if (filled && entry.onRemove != null)
                        Positioned(
                          left: KioskSheetSpacing.choiceRemoveLeft * u,
                          top: KioskSheetSpacing.choiceRemoveTop * u,
                          child: KioskTap(
                            onTap: entry.onRemove,
                            child: chip(
                              KioskSheetSpacing.choiceRemove * u,
                              SvgPicture.asset(Images.kioskSheetChipX,
                                  width: KioskSheetSpacing.choiceRemoveIcon * u,
                                  height:
                                      KioskSheetSpacing.choiceRemoveIcon * u),
                            ),
                          ),
                        ),
                      if (filled && entry.quantity > 1)
                        Positioned(
                          left: KioskSheetSpacing.choiceQtyLeft * u,
                          top: KioskSheetSpacing.choiceQtyTop * u,
                          child: chip(
                            KioskSheetSpacing.choiceQty * u,
                            Text('${entry.quantity}',
                                maxLines: 1,
                                style: KioskTextStyles.choiceQty(u)),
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
                    style: KioskTextStyles.choiceLabel(u, filled: filled),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Option tiles
// ---------------------------------------------------------------------------

/// Figma "option tile / POS style v5" (2619:2002 / 2619:2025): 772 wide,
/// label + price + allergen discs, − / + zones and the count badge for a
/// selected multi-pick add-on ([quantity] set).
///
/// Two variants, chosen PER OPTION from its own image (resolved by the caller
/// exactly as the summary strip does):
/// - [image] non-empty and loading fine → photo box above label/price/allergens;
/// - empty, or the file fails to load → the 2660 text layout, centred.
/// [height] is the row height (Figma px) so a mixed group stays uniform.
class _SheetOptionTile extends StatefulWidget {
  final double u;
  final double height;
  final String image;
  final String label;
  final String price;
  final bool selected;
  final int? quantity;
  final Set<KioskAllergen> allergens;
  final VoidCallback onTap;
  final VoidCallback? onIncrement;
  final VoidCallback? onDecrement;
  const _SheetOptionTile({
    required this.u,
    required this.label,
    required this.price,
    required this.selected,
    required this.onTap,
    this.height = KioskSheetSpacing.tileHeight,
    this.image = '',
    this.quantity,
    this.allergens = const {},
    this.onIncrement,
    this.onDecrement,
  });

  /// URLs that failed this session: drawn as text tiles without re-fetching.
  static final Set<String> failed = <String>{};

  @override
  State<_SheetOptionTile> createState() => _SheetOptionTileState();
}

class _SheetOptionTileState extends State<_SheetOptionTile> {
  bool get _hasImage =>
      widget.image.isNotEmpty &&
      !_SheetOptionTile.failed.contains(widget.image);

  void _onImageFailed() {
    if (_SheetOptionTile.failed.add(widget.image) && mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final double u = widget.u;
    final double w = KioskSheetSpacing.tileWidth * u;
    final double h = widget.height * u;
    final List<KioskAllergen> discs =
        KioskAllergen.values.where(widget.allergens.contains).toList();
    final bool counter = widget.quantity != null;

    Widget zone(String asset, VoidCallback? onTap, {required bool left}) =>
        Positioned(
          left: left ? 0 : null,
          right: left ? null : 0,
          top: 0,
          bottom: 0,
          width: KioskSheetSpacing.tileCounterZone * u,
          child: KioskTap(
            onTap: onTap,
            child: Center(
              child: SvgPicture.asset(asset,
                  width: KioskSheetSpacing.tileSign * u,
                  height: KioskSheetSpacing.tileSign * u),
            ),
          ),
        );

    final Widget labelText = Text(widget.label,
        textAlign: TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: KioskTextStyles.optionLabel(u));
    final Widget priceRow = SizedBox(
      height: KioskSheetSpacing.tilePriceRow * u,
      child: Center(
        child: Text(widget.price,
            maxLines: 1, style: KioskTextStyles.optionPrice(u)),
      ),
    );
    Widget allergenRow() => SizedBox(
          height: KioskSheetSpacing.tileAllergen * u,
          child: discs.isEmpty
              ? null
              : Center(
                  child: _SheetAllergenDiscs(
                    allergens: discs,
                    size: KioskSheetSpacing.tileAllergen * u,
                    glyph: KioskSheetSpacing.tileAllergenGlyph * u,
                    gap: KioskSheetSpacing.tileAllergenGap * u,
                  ),
                ),
        );

    final double innerW =
        (KioskSheetSpacing.tileWidth - 2 * KioskSheetSpacing.tilePadH) * u;
    final List<Widget> content = _hasImage
        ? [
            // IMAGE variant: photo box, then two reserved label lines, price,
            // allergen row — fixed rows so every tile in the row lines up.
            Positioned(
              left: KioskSheetSpacing.tilePadH * u,
              right: KioskSheetSpacing.tilePadH * u,
              top: KioskSheetSpacing.tileImageTop * u,
              child: Column(
                children: [
                  SizedBox(
                    width: innerW,
                    height: KioskSheetSpacing.tileImageHeight * u,
                    child: CustomImageWidget(
                      image: widget.image,
                      width: innerW,
                      height: KioskSheetSpacing.tileImageHeight * u,
                      fit: BoxFit.contain,
                      emptyWhenMissing: true,
                      filterQuality: FilterQuality.high,
                      loading: const ColoredBox(color: KioskColors.card),
                      fallback: _ImageFailedSignal(onFailed: _onImageFailed),
                    ),
                  ),
                  SizedBox(height: KioskSheetSpacing.tileTextGap * u),
                  SizedBox(
                    height: KioskSheetSpacing.tileLabelTwoLines * u,
                    child: Center(child: labelText),
                  ),
                  SizedBox(height: KioskSheetSpacing.tileTextGap * u),
                  priceRow,
                  SizedBox(height: KioskSheetSpacing.tileTextGap * u),
                  allergenRow(),
                ],
              ),
            ),
          ]
        : [
            // TEXT variant: the 2660 layout, centred in whatever row height.
            Positioned.fill(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  KioskSheetSpacing.tilePadH * u,
                  0,
                  KioskSheetSpacing.tilePadH * u,
                  KioskSheetSpacing.tilePadBottom * u,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    labelText,
                    SizedBox(height: KioskSheetSpacing.tileTextGap * u),
                    priceRow,
                  ],
                ),
              ),
            ),
            if (discs.isNotEmpty)
              Positioned(
                left: 0,
                right: 0,
                top: (KioskSheetSpacing.tileAllergenTop +
                        (widget.height - KioskSheetSpacing.tileHeight) / 2) *
                    u,
                child: allergenRow(),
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
              onTap: widget.onTap,
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: KioskColors.card,
                  borderRadius:
                      BorderRadius.circular(KioskSheetSpacing.tileRadius * u),
                  border: Border.all(
                    color: widget.selected
                        ? KioskColors.ink
                        : KioskColors.cardBorder,
                    width: (widget.selected
                            ? KioskSheetSpacing.tileBorderSelected
                            : KioskSheetSpacing.tileBorder) *
                        u,
                  ),
                ),
                child: Stack(children: content),
              ),
            ),
          ),
          if (counter) ...[
            zone(Images.kioskSheetMinus, widget.onDecrement, left: true),
            zone(Images.kioskSheetPlus, widget.onIncrement, left: false),
            Positioned(
              top: KioskSheetSpacing.tileQtyBadgeTop * u,
              right: KioskSheetSpacing.tileQtyBadgeRight * u,
              child: Container(
                width: KioskSheetSpacing.tileQtyBadge * u,
                height: KioskSheetSpacing.tileQtyBadge * u,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                    color: KioskColors.ink, shape: BoxShape.circle),
                child: Text('${widget.quantity}',
                    maxLines: 1, style: KioskTextStyles.optionQty(u)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Rendered by CustomImageWidget in place of a missing / broken file: tells
/// the tile (after this frame) to switch to its text layout.
class _ImageFailedSignal extends StatefulWidget {
  final VoidCallback onFailed;
  const _ImageFailedSignal({required this.onFailed});

  @override
  State<_ImageFailedSignal> createState() => _ImageFailedSignalState();
}

class _ImageFailedSignalState extends State<_ImageFailedSignal> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.onFailed());
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// Figma `option/Cup` / `option/Can`: 1172x860, photo 500x600 over the label,
/// radio top-right.
class _SheetImageCard extends StatelessWidget {
  final double u;
  final String label;
  final String? assetImage;
  final String image;
  final bool selected;
  final VoidCallback onTap;
  const _SheetImageCard({
    required this.u,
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
          color: KioskColors.card,
          borderRadius: BorderRadius.circular(KioskSheetSpacing.tileRadius * u),
          border: Border.all(
            color: selected ? KioskColors.ink : KioskColors.cardBorder,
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
                  Text(label, maxLines: 1, style: KioskTextStyles.cardLabel(u)),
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
  final Product product;
  final bool isLastStep;
  final bool canAdvance;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onAddToCart;
  const _SheetFooter({
    required this.u,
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
      color: KioskColors.cream,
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
                      borderRadius: radius,
                      border: Border.all(
                          color: KioskColors.ink,
                          width: KioskSheetSpacing.previousBorder * u),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        kioskTranslate(context, 'previous', 'Previous')
                            .toUpperCase(),
                        maxLines: 1,
                        style: KioskTextStyles.previous(u),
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
                          ? KioskColors.ink
                          : KioskColors.primaryDisabled,
                      borderRadius: radius,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(primary,
                          maxLines: 1, style: KioskTextStyles.primary(u)),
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
