part of 'kiosk_product_customize_sheet.dart';

// ===========================================================================
// PORTRAIT "YOUR CHOICES" POPUP — Figma 2657:1611
// ===========================================================================
// Opened by the "+N MORE" tile of the portrait sheet. It lists every current
// selection and edits the same [ProductProvider] state the step pages use, so
// the sheet behind it stays live. Sections come from the step flow's own pages,
// which also gives CHANGE / CHOOSE the exact page to return to. Presentation
// only; landscape has its own popup and never reaches this file.
//
// Sizes are Figma px x `u = width / 2572`.
// ===========================================================================

extension _PortraitChoices on _KioskProductCustomizeStepScreenState {
  void _showPortraitChoices(BuildContext context) {
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: kioskTranslate(context, 'your_choices', 'Your choices'),
      barrierColor: KioskChoicesSpec.scrim,
      transitionDuration: KioskChoicesSpec.transition,
      pageBuilder: (dialogContext, _, __) => LayoutBuilder(
        builder: (_, constraints) {
          final double u = constraints.maxWidth / KioskSpacing.frameWidth;
          // Only the popup itself absorbs taps; around it the barrier does.
          return Center(
            child: Material(
              type: MaterialType.transparency,
              child: _ChoicesPopup(
                u: u,
                product: product,
                pages: _pages,
                onClose: () => Navigator.of(dialogContext).pop(),
                onEditPage: (index) {
                  Navigator.of(dialogContext).pop();
                  // The flow can be remounted underneath (live A/B switch).
                  if (mounted) _goToPage(index);
                },
              ),
            ),
          );
        },
      ),
      transitionBuilder: (_, animation, __, child) {
        final curved =
            CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.94, end: 1).animate(curved),
            child: child,
          ),
        );
      },
    );
  }
}

class _ChoicesPopup extends StatelessWidget {
  final double u;
  final Product product;
  final List<_StepPage> pages;
  final VoidCallback onClose;
  final ValueChanged<int> onEditPage;
  const _ChoicesPopup({
    required this.u,
    required this.product,
    required this.pages,
    required this.onClose,
    required this.onEditPage,
  });

  @override
  Widget build(BuildContext context) {
    final ProductProvider picks = context.watch<ProductProvider>();
    final bool showImages = context.watch<KioskAuthProvider>().showImages;

    return Container(
      width: KioskChoicesSpec.width * u,
      height: KioskChoicesSpec.height * u,
      padding: EdgeInsets.all(KioskChoicesSpec.padding * u),
      decoration: BoxDecoration(
        color: KioskColors.card,
        borderRadius: BorderRadius.circular(KioskChoicesSpec.radius * u),
        border: Border.all(
            color: KioskChoicesSpec.ink, width: KioskChoicesSpec.border * u),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 60 * u,
            offset: Offset(0, 20 * u),
          ),
        ],
      ),
      child: Column(
        children: [
          _ChoicesHeader(u: u, onBack: onClose),
          SizedBox(height: KioskChoicesSpec.gap * u),
          SizedBox(
            width: KioskChoicesSpec.innerWidth * u,
            height: KioskChoicesSpec.scrollHeight * u,
            child: _ChoicesScroll(
                u: u, children: _items(context, picks, showImages)),
          ),
          SizedBox(height: KioskChoicesSpec.gap * u),
          _ChoicesDoneButton(u: u, onTap: onClose),
        ],
      ),
    );
  }

  /// Section label, rows and dividers, in page order: variations, add-on
  /// groups, cup or can. A section with nothing to list is left out entirely.
  List<Widget> _items(
      BuildContext context, ProductProvider picks, bool showImages) {
    final List<({String label, List<Widget> rows})> sections = [];
    for (int p = 0; p < pages.length; p++) {
      final _StepPage page = pages[p];
      final AddOnGroup? group = page.addOnGroup;
      if (group != null) {
        final List<Widget> rows =
            _addOnRows(context, picks, group, p, showImages);
        if (rows.isEmpty) continue;
        final String name = _groupHeading(
            null, group.name, kioskTranslate(context, 'add_ons', 'Add-ons'));
        // One row per distinct add-on, so the row count is N.
        sections.add((label: '$name (${rows.length}):', rows: rows));
        continue;
      }
      for (final entry in page.variations) {
        if (entry.key >= picks.selectedVariations.length) continue;
        final String fallback = page.step == _CustomizeStep.cupOrCan
            ? kioskTranslate(context, 'cup_or_can', 'Cup or can')
            : kioskTranslate(context, 'milks', 'Milk');
        sections.add((
          label: '${_groupHeading(null, entry.value.name, fallback)}:',
          rows: _variationRows(context, picks, entry, p, showImages),
        ));
      }
    }

    return [
      for (int i = 0; i < sections.length; i++) ...[
        if (i > 0)
          Container(
            width: KioskChoicesSpec.rowWidth * u,
            height: KioskChoicesSpec.divider * u,
            color: KioskChoicesSpec.line,
          ),
        Text(sections[i].label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: KioskTextStyles.popupSection(u)),
        ...sections[i].rows,
      ],
    ];
  }

  /// One row per picked value, or a single "Not chosen yet" row.
  List<Widget> _variationRows(BuildContext context, ProductProvider picks,
      MapEntry<int, Variation> entry, int page, bool showImages) {
    final splash = Provider.of<SplashProvider>(context, listen: false);
    final List<VariationValue> values = entry.value.variationValues ?? [];
    final List<bool?> selected = picks.selectedVariations[entry.key];
    final bool cupOrCan = pages[page].step == _CustomizeStep.cupOrCan;

    Widget action(String key, String fallback) => _ChoicesActionButton(
          u: u,
          label: kioskTranslate(context, key, fallback).toUpperCase(),
          onTap: () => onEditPage(page),
        );

    final List<Widget> rows = [];
    for (int i = 0; i < values.length; i++) {
      if (i >= selected.length || selected[i] != true) continue;
      final VariationValue value = values[i];
      final String name = (value.level ?? entry.value.name ?? '').trim();
      final String image = KioskProductImageHelper.optionCardImageUrl(
        value: value,
        productImageBaseUrl: splash.baseUrls?.productImageUrl,
      );
      final double price = value.optionPrice ?? 0;
      rows.add(_ChoiceRow(
        key: ValueKey('choice-variation-${entry.key}-$i'),
        u: u,
        thumb: !showImages
            ? null
            : _ChoiceThumb(
                u: u,
                child: cupOrCan
                    ? _VesselImage(
                        assetImage: _localVesselAsset(name), image: image)
                    : _OptionImageSlot(
                        image: _choiceImageUrl(image), fit: BoxFit.contain),
              ),
        name: name,
        price: isOptionFree(picks, entry.key, entry.value, i)
            ? complimentaryFreeLabel(context)
            : price > 0
                ? _sheetPrice(context, price)
                : null,
        trailing: action('change', 'Change'),
      ));
    }
    if (rows.isNotEmpty) return rows;
    return [
      _ChoiceRow(
        key: ValueKey('choice-empty-${entry.key}'),
        u: u,
        thumb: showImages ? _ChoiceEmptyThumb(u: u) : null,
        name: kioskTranslate(context, 'not_chosen_yet', 'Not chosen yet'),
        trailing: action('choose', 'Choose'),
      ),
    ];
  }

  /// [group]'s active add-ons in catalogue order.
  List<Widget> _addOnRows(BuildContext context, ProductProvider picks,
      AddOnGroup group, int page, bool showImages) {
    final List<int> indexes = [
      for (final a in group.addons)
        if (product.indexOfAddOn(a.id) != null) product.indexOfAddOn(a.id)!,
    ]..sort();

    return [
      for (final int index in indexes)
        if (index < picks.addOnActiveList.length &&
            picks.addOnActiveList[index])
          Builder(
            key: ValueKey('choice-addon-$index'),
            builder: (context) {
              final AddOns addon = product.addOns![index];
              final int quantity = picks.addOnQtyList[index] ?? 1;
              final int free = addOnFreeUnits(picks, product, addon);
              void remove() =>
                  kioskRemoveAddOn(context, product, picks, addon, index);

              final Widget? trailing;
              if (addon.isDefault) {
                trailing = null;
              } else if (group.isSingle && _addOnGroupRequired(group)) {
                // Can only be swapped, never emptied.
                trailing = _ChoicesActionButton(
                  u: u,
                  label:
                      kioskTranslate(context, 'change', 'Change').toUpperCase(),
                  onTap: () => onEditPage(page),
                );
              } else if (!group.showsStepper(addon)) {
                trailing = _ChoicesTrash(
                    u: u, onTap: remove, alignment: Alignment.topRight);
              } else if (quantity > 1) {
                trailing = _ChoicesStepper(
                  u: u,
                  quantity: quantity,
                  onDecrement: () => picks.setAddOnQuantity(false, index),
                  onIncrement: () => picks.setAddOnQuantity(true, index),
                  canIncrement: picks.canAddMoreOfAddOn(index),
                );
              } else {
                trailing = _ChoicesSingleCounter(
                  u: u,
                  quantity: quantity,
                  onRemove: remove,
                  onIncrement: () => picks.setAddOnQuantity(true, index),
                  canIncrement: picks.canAddMoreOfAddOn(index),
                );
              }

              return _ChoiceRow(
                u: u,
                thumb: showImages
                    ? _ChoiceThumb(
                        u: u,
                        child: _OptionImageSlot(
                          image:
                              _choiceImageUrl(_addonImageUrl(context, addon)),
                          fit: BoxFit.contain,
                        ),
                      )
                    : null,
                name: (addon.name ?? '').trim(),
                // The line total: unit price x the portions that are charged.
                price: free > 0 && free >= quantity
                    ? complimentaryFreeLabel(context)
                    : _sheetPrice(
                        context, addon.effectivePrice * (quantity - free)),
                trailing: trailing,
              );
            },
          ),
    ];
  }
}

/// Back button + centred title.
class _ChoicesHeader extends StatelessWidget {
  final double u;
  final VoidCallback onBack;
  const _ChoicesHeader({required this.u, required this.onBack});

  @override
  Widget build(BuildContext context) {
    const double bleed = (KioskChoicesSpec.backArt - KioskChoicesSpec.back) / 2;
    return SizedBox(
      width: KioskChoicesSpec.innerWidth * u,
      height: KioskChoicesSpec.headerHeight * u,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: (KioskChoicesSpec.backLeft - bleed) * u,
            top: -bleed * u,
            child: SvgPicture.asset(Images.kioskChoicesBackCircle,
                width: KioskChoicesSpec.backArt * u,
                height: KioskChoicesSpec.backArt * u),
          ),
          Positioned(
            left: KioskChoicesSpec.chevronLeft * u,
            top: KioskChoicesSpec.chevronTop * u,
            child: SvgPicture.asset(Images.kioskChoicesChevron,
                width: KioskChoicesSpec.chevronWidth * u,
                height: KioskChoicesSpec.chevronHeight * u),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: KioskChoicesSpec.titleTop * u,
            child: Padding(
              // Keeps a long translation clear of the back button.
              padding: EdgeInsets.symmetric(
                  horizontal:
                      (KioskChoicesSpec.back + KioskChoicesSpec.rowGap) * u),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  kioskTranslate(context, 'your_choices', 'Your choices')
                      .toUpperCase(),
                  maxLines: 1,
                  style: KioskTextStyles.popupTitle(u),
                ),
              ),
            ),
          ),
          Positioned(
            key: const ValueKey('choices-back'),
            left: KioskChoicesSpec.backLeft * u,
            top: 0,
            width: KioskChoicesSpec.back * u,
            height: KioskChoicesSpec.back * u,
            child: KioskTap(onTap: onBack, child: const SizedBox.expand()),
          ),
        ],
      ),
    );
  }
}

/// The fixed scroll viewport: list, scrollbar (thumb proportional to
/// viewport / content) and a bottom fade shown only while more is below.
class _ChoicesScroll extends StatefulWidget {
  final double u;
  final List<Widget> children;
  const _ChoicesScroll({required this.u, required this.children});

  @override
  State<_ChoicesScroll> createState() => _ChoicesScrollState();
}

class _ChoicesScrollState extends State<_ChoicesScroll> {
  final ScrollController _controller = ScrollController();
  final ValueNotifier<bool> _moreBelow = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _controller.dispose();
    _moreBelow.dispose();
    super.dispose();
  }

  bool _read(ScrollMetrics metrics) {
    _moreBelow.value = metrics.extentAfter > 0.5;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final double u = widget.u;
    final Radius radius = Radius.circular(KioskChoicesSpec.scrollbarRadius * u);
    return Stack(
      children: [
        Positioned.fill(
          child: NotificationListener<ScrollMetricsNotification>(
            onNotification: (n) => _read(n.metrics),
            child: NotificationListener<ScrollUpdateNotification>(
              onNotification: (n) => _read(n.metrics),
              child: RawScrollbar(
                controller: _controller,
                thumbVisibility: true,
                trackVisibility: true,
                interactive: false,
                thickness: KioskChoicesSpec.scrollbar * u,
                radius: radius,
                trackRadius: radius,
                thumbColor: KioskChoicesSpec.ink,
                trackColor: KioskChoicesSpec.scrollTrack,
                trackBorderColor: Colors.transparent,
                minThumbLength: KioskChoicesSpec.rowHeight * u,
                padding: EdgeInsets.zero,
                child: ScrollConfiguration(
                  // No second, platform-default scrollbar on desktop web.
                  behavior: ScrollConfiguration.of(context)
                      .copyWith(scrollbars: false),
                  // Not lazy: the thumb is sized from the true content height.
                  child: SingleChildScrollView(
                    controller: _controller,
                    physics: const ClampingScrollPhysics(),
                    padding: EdgeInsets.only(
                        right: (KioskChoicesSpec.innerWidth -
                                KioskChoicesSpec.rowWidth) *
                            u),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (int i = 0; i < widget.children.length; i++) ...[
                          if (i > 0)
                            SizedBox(height: KioskChoicesSpec.sectionGap * u),
                          widget.children[i],
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          bottom: 0,
          width: KioskChoicesSpec.rowWidth * u,
          height: KioskChoicesSpec.fadeHeight * u,
          child: IgnorePointer(
            child: ValueListenableBuilder<bool>(
              valueListenable: _moreBelow,
              builder: (context, more, _) => more
                  ? DecoratedBox(
                      key: const ValueKey('choices-fade'),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(
                            KioskChoicesSpec.scrollbarRadius * u),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            KioskColors.card.withValues(alpha: 0),
                            KioskColors.card,
                          ],
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ),
      ],
    );
  }
}

/// The one row every state uses: optional thumb, name (+ price), optional
/// trailing control. A null [thumb] (pictures off) drops the column.
class _ChoiceRow extends StatelessWidget {
  final double u;
  final Widget? thumb;
  final String name;
  final String? price;
  final Widget? trailing;
  const _ChoiceRow({
    super.key,
    required this.u,
    required this.thumb,
    required this.name,
    this.price,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final SizedBox gap = SizedBox(width: KioskChoicesSpec.rowGap * u);
    return Container(
      width: KioskChoicesSpec.rowWidth * u,
      height: KioskChoicesSpec.rowHeight * u,
      clipBehavior: Clip.antiAlias,
      // The border adds its own width to these insets.
      padding: EdgeInsets.fromLTRB(
        KioskChoicesSpec.rowPadLeft * u,
        KioskChoicesSpec.rowPadV * u,
        KioskChoicesSpec.rowPadRight * u,
        KioskChoicesSpec.rowPadV * u,
      ),
      decoration: BoxDecoration(
        color: KioskChoicesSpec.rowFill,
        borderRadius: BorderRadius.circular(KioskChoicesSpec.rowRadius * u),
        border: Border.all(
            color: KioskChoicesSpec.line,
            width: KioskChoicesSpec.rowBorder * u),
      ),
      child: Row(
        children: [
          if (thumb != null) ...[thumb!, gap],
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: KioskTextStyles.popupRowName(u)),
                if (price != null) ...[
                  SizedBox(height: KioskChoicesSpec.textGap * u),
                  Text(price!,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: KioskTextStyles.popupRowPrice(u)),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[gap, trailing!],
        ],
      ),
    );
  }
}

class _ChoiceThumb extends StatelessWidget {
  final double u;
  final Widget child;
  const _ChoiceThumb({required this.u, required this.child});

  @override
  Widget build(BuildContext context) => Container(
        key: const ValueKey('choice-thumb'),
        width: KioskChoicesSpec.thumb * u,
        height: KioskChoicesSpec.thumb * u,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(KioskChoicesSpec.rowRadius * u),
          border: Border.all(
              color: KioskChoicesSpec.line,
              width: KioskChoicesSpec.rowBorder * u),
        ),
        child: SizedBox(
          width: KioskChoicesSpec.thumbImage * u,
          height: KioskChoicesSpec.thumbImage * u,
          child: child,
        ),
      );
}

class _ChoiceEmptyThumb extends StatelessWidget {
  final double u;
  const _ChoiceEmptyThumb({required this.u});

  @override
  Widget build(BuildContext context) => Container(
        key: const ValueKey('choice-thumb'),
        width: KioskChoicesSpec.thumb * u,
        height: KioskChoicesSpec.thumb * u,
        alignment: Alignment.center,
        foregroundDecoration: _DashedBorderDecoration(
          color: KioskChoicesSpec.line,
          strokeWidth: KioskChoicesSpec.rowBorder * u,
          radius: KioskChoicesSpec.rowRadius * u,
        ),
        child: Text('+', style: KioskTextStyles.popupEmptyPlus(u)),
      );
}

/// CHANGE / CHOOSE.
class _ChoicesActionButton extends StatelessWidget {
  final double u;
  final String label;
  final VoidCallback onTap;
  const _ChoicesActionButton(
      {required this.u, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => KioskTap(
        onTap: onTap,
        child: Container(
          height: KioskChoicesSpec.actionHeight * u,
          padding:
              EdgeInsets.symmetric(horizontal: KioskChoicesSpec.actionPadH * u),
          decoration: BoxDecoration(
            color: KioskChoicesSpec.buttonFill,
            borderRadius:
                BorderRadius.circular(KioskChoicesSpec.actionRadius * u),
            border: Border.all(
                color: KioskChoicesSpec.ink,
                width: KioskChoicesSpec.actionBorder * u),
          ),
          child: Center(
            widthFactor: 1,
            child:
                Text(label, maxLines: 1, style: KioskTextStyles.popupAction(u)),
          ),
        ),
      );
}

/// Trash glyph. The tap area is the full counter height.
class _ChoicesTrash extends StatelessWidget {
  final double u;
  final VoidCallback onTap;

  /// Left inside the quantity-1 counter; right when it stands alone, so the
  /// glyph meets the row's edge while keeping the same tap area.
  final Alignment alignment;
  const _ChoicesTrash(
      {required this.u,
      required this.onTap,
      this.alignment = Alignment.topLeft});

  @override
  Widget build(BuildContext context) => KioskTap(
        key: const ValueKey('choices-trash'),
        onTap: onTap,
        child: SizedBox(
          width: KioskChoicesSpec.singleQtyLeft * u,
          height: KioskChoicesSpec.counterHeight * u,
          child: Align(
            alignment: alignment,
            child: Padding(
              padding: EdgeInsets.only(top: KioskChoicesSpec.trashTop * u),
              child: SvgPicture.asset(Images.kioskChoicesTrash,
                  width: KioskChoicesSpec.trashWidth * u,
                  height: KioskChoicesSpec.trashHeight * u),
            ),
          ),
        ),
      );
}

/// Quantity 1: trash, number, filled +.
class _ChoicesSingleCounter extends StatelessWidget {
  final double u;
  final int quantity;
  final VoidCallback onRemove;
  final VoidCallback onIncrement;
  final bool canIncrement;
  const _ChoicesSingleCounter({
    required this.u,
    required this.quantity,
    required this.onRemove,
    required this.onIncrement,
    this.canIncrement = true,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
        width: KioskChoicesSpec.singleWidth * u,
        height: KioskChoicesSpec.counterHeight * u,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
                left: 0, top: 0, child: _ChoicesTrash(u: u, onTap: onRemove)),
            _quantityAt(u, quantity,
                left: KioskChoicesSpec.singleQtyLeft,
                width: KioskChoicesSpec.singleQtyWidth,
                size: KioskChoicesSpec.singleGlyph),
            Positioned(
              left: KioskChoicesSpec.singlePlusLeft * u,
              top: KioskChoicesSpec.buttonTop * u,
              child: AddOnPlusFade(
                canIncrement: canIncrement,
                child: _ChoicesStepButton(
                  key: const ValueKey('choices-plus'),
                  u: u,
                  width: KioskChoicesSpec.singleButtonWidth,
                  radius: KioskChoicesSpec.singleButtonRadius,
                  glyph: '+',
                  glyphSize: KioskChoicesSpec.singleGlyph,
                  filled: true,
                  onTap: onIncrement,
                ),
              ),
            ),
          ],
        ),
      );
}

/// Quantity 2+: outlined −, number, filled +.
class _ChoicesStepper extends StatelessWidget {
  final double u;
  final int quantity;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;
  final bool canIncrement;
  const _ChoicesStepper({
    required this.u,
    required this.quantity,
    required this.onDecrement,
    required this.onIncrement,
    this.canIncrement = true,
  });

  @override
  Widget build(BuildContext context) {
    Widget button(String key, String glyph, bool filled, VoidCallback onTap) =>
        _ChoicesStepButton(
          key: ValueKey(key),
          u: u,
          width: KioskChoicesSpec.stepButtonWidth,
          radius: KioskChoicesSpec.stepButtonRadius,
          glyph: glyph,
          glyphSize: KioskChoicesSpec.stepGlyph,
          filled: filled,
          onTap: onTap,
        );
    return SizedBox(
      width: KioskChoicesSpec.stepWidth * u,
      height: KioskChoicesSpec.counterHeight * u,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            top: KioskChoicesSpec.buttonTop * u,
            child: button('choices-minus', '-', false, onDecrement),
          ),
          _quantityAt(u, quantity,
              left: KioskChoicesSpec.stepButtonWidth,
              width: KioskChoicesSpec.stepQtyWidth,
              size: KioskChoicesSpec.stepGlyph),
          Positioned(
            right: 0,
            top: KioskChoicesSpec.buttonTop * u,
            child: AddOnPlusFade(
              canIncrement: canIncrement,
              child: button('choices-plus', '+', true, onIncrement),
            ),
          ),
        ],
      ),
    );
  }
}

Widget _quantityAt(double u, int quantity,
        {required double left, required double width, required double size}) =>
    Positioned(
      left: left * u,
      width: width * u,
      top: 0,
      bottom: 0,
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          // A two-digit quantity may use the room either side of a narrow box.
          child: Text('$quantity',
              maxLines: 1, style: KioskTextStyles.popupQty(u, size)),
        ),
      ),
    );

class _ChoicesStepButton extends StatelessWidget {
  final double u;
  final double width;
  final double radius;
  final String glyph;
  final double glyphSize;
  final bool filled;
  final VoidCallback onTap;
  const _ChoicesStepButton({
    super.key,
    required this.u,
    required this.width,
    required this.radius,
    required this.glyph,
    required this.glyphSize,
    required this.filled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => KioskTap(
        onTap: onTap,
        child: Container(
          width: width * u,
          height: KioskChoicesSpec.buttonHeight * u,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: filled ? KioskChoicesSpec.ink : null,
            borderRadius: BorderRadius.circular(radius * u),
            border: Border.all(
                color: KioskChoicesSpec.ink,
                width: KioskChoicesSpec.buttonBorder * u),
          ),
          child: Text(glyph,
              maxLines: 1,
              style:
                  KioskTextStyles.popupStepGlyph(u, glyphSize, filled: filled)),
        ),
      );
}

class _ChoicesDoneButton extends StatelessWidget {
  final double u;
  final VoidCallback onTap;
  const _ChoicesDoneButton({required this.u, required this.onTap});

  @override
  Widget build(BuildContext context) => KioskTap(
        onTap: onTap,
        child: Container(
          key: const ValueKey('choices-done'),
          width: KioskChoicesSpec.innerWidth * u,
          height: KioskChoicesSpec.doneHeight * u,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: KioskChoicesSpec.ink,
            borderRadius: BorderRadius.circular(KioskChoicesSpec.radius * u),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 28 * u,
                offset: Offset(0, 9.333 * u),
              ),
            ],
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              kioskTranslate(context, 'done', 'Done').toUpperCase(),
              maxLines: 1,
              style: KioskTextStyles.popupDone(u),
            ),
          ),
        ),
      );
}
