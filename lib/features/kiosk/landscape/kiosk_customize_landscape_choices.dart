part of '../screens/kiosk_product_customize_sheet.dart';

// =============================================================================
// LANDSCAPE "YOUR CHOICES" POP-UP — Figma 2802:2263, card 2802:2827
// =============================================================================
// Opened by the "+N MORE" square. Lists every pick and edits the same
// [ProductProvider] state as the steps, so the sheet behind it stays live.
// CHANGE / CHOOSE close it and slide to that step. Shown with
// [showLandscapePopup], like the other landscape pop-ups.
// =============================================================================

class _LandscapeChoicesSpec {
  _LandscapeChoicesSpec._();

  static const double height = 785;
  static const double listTop = 105;
  static const double listHeight = 560;
  static const double gap = 8;
  static const double rowHeight = 70;
  static const double fade = 70;
  static const double doneTop = 685;
  static const double doneHeight = 60;
  static const double stepWidth = 47.27;
  static const double stepHeight = 35.06;
  static const double stepGap = 56.56;
}

class _LandscapeChoicesPopup extends StatelessWidget {
  final double s;
  final Product product;
  final List<_StepPage> pages;
  final VoidCallback onClose;
  final ValueChanged<int> onEditPage;
  const _LandscapeChoicesPopup({
    required this.s,
    required this.product,
    required this.pages,
    required this.onClose,
    required this.onEditPage,
  });

  TextStyle _text(TextStyle base, double size,
          {Color color = LandscapePopupSpec.ink}) =>
      base.copyWith(
          fontSize: size * s, height: 1.2, letterSpacing: 0, color: color);

  @override
  Widget build(BuildContext context) {
    final ProductProvider picks = context.watch<ProductProvider>();
    final bool showImages = context.watch<KioskAuthProvider>().showImages;
    const double back = KioskChoicesSpec.backArt;
    // The portrait back circle's art, at this frame's 53.78 outer size.
    final double backUnit = 53.78 / back * s;

    return Material(
      key: const ValueKey('landscape-choices'),
      color: LandscapePopupSpec.card,
      borderRadius: BorderRadius.circular(LandscapePopupSpec.cardRadius * s),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: LandscapePopupSpec.cardWidth * s,
        height: _LandscapeChoicesSpec.height * s,
        child: Stack(
          children: [
            Positioned(
              left: 120 * s,
              right: 120 * s,
              top: 44 * s,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  kioskTranslate(context, 'your_choices', 'Your choices'),
                  maxLines: 1,
                  style: _text(loewExtraBold, LandscapePopupSpec.titleSize),
                ),
              ),
            ),
            Positioned(
              left: 38.55 * s,
              top: 32.55 * s,
              child: KioskTap(
                key: const ValueKey('landscape-choices-back'),
                onTap: onClose,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SvgPicture.asset(Images.kioskChoicesBackCircle,
                        width: back * backUnit, height: back * backUnit),
                    SvgPicture.asset(Images.kioskChoicesChevron,
                        width: 12.63 * s, height: 21.06 * s),
                  ],
                ),
              ),
            ),
            Positioned(
              left: LandscapePopupSpec.sidePadding * s,
              right: 24 * s,
              top: _LandscapeChoicesSpec.listTop * s,
              height: _LandscapeChoicesSpec.listHeight * s,
              child: _LandscapeChoicesList(
                s: s,
                children: _items(context, picks, showImages),
              ),
            ),
            Positioned(
              left: LandscapePopupSpec.sidePadding * s,
              right: LandscapePopupSpec.sidePadding * s,
              top: _LandscapeChoicesSpec.doneTop * s,
              height: _LandscapeChoicesSpec.doneHeight * s,
              child: KioskTap(
                key: const ValueKey('landscape-choices-done'),
                onTap: onClose,
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: LandscapePopupSpec.ink,
                    borderRadius: BorderRadius.circular(10 * s),
                  ),
                  child: Text(
                    kioskTranslate(context, 'done', 'Done').toUpperCase(),
                    maxLines: 1,
                    style: _text(loewBold, 16, color: Colors.white),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Label + rows per step, divider between steps. An add-on group with
  /// nothing picked is left out; an unanswered variation shows "Not chosen
  /// yet".
  List<Widget> _items(
      BuildContext context, ProductProvider picks, bool showImages) {
    final List<Widget> out = [];
    for (int p = 0; p < pages.length; p++) {
      final _StepPage page = pages[p];
      final List<Widget> rows = page.addOnGroup != null
          ? _addOnRows(context, picks, page.addOnGroup!, p, showImages)
          : _variationRows(context, picks, page, p, showImages);
      if (rows.isEmpty) continue;
      final String label = _landscapePageLabel(context, pages, page);
      if (out.isNotEmpty) {
        out.add(Container(height: s, color: LandscapePopupSpec.borderSoft));
      }
      out.add(Text(
        page.addOnGroup != null ? '$label (${rows.length}):' : '$label:',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: _text(loewExtraBold, 14),
      ));
      out.addAll(rows);
    }
    return out;
  }

  List<Widget> _variationRows(BuildContext context, ProductProvider picks,
      _StepPage page, int index, bool showImages) {
    final splash = Provider.of<SplashProvider>(context, listen: false);
    final List<Widget> rows = [];
    for (final entry in page.variations) {
      if (entry.key >= picks.selectedVariations.length) continue;
      final List<VariationValue> values = entry.value.variationValues ?? [];
      final List<bool?> picked = picks.selectedVariations[entry.key];
      for (int i = 0; i < values.length && i < picked.length; i++) {
        if (picked[i] != true) continue;
        final String name = (values[i].level ?? entry.value.name ?? '').trim();
        final String image = KioskProductImageHelper.optionCardImageUrl(
          value: values[i],
          productImageBaseUrl: splash.baseUrls?.productImageUrl,
        );
        final double price = values[i].optionPrice ?? 0;
        rows.add(_row(
          thumb: !showImages
              ? null
              : page.step == _CustomizeStep.cupOrCan
                  ? _VesselImage(
                      assetImage: kioskLocalVesselAsset(name), image: image)
                  : _OptionImageSlot(
                      image: _choiceImageUrl(image), fit: BoxFit.contain),
          name: name,
          price: isOptionFree(picks, entry.key, entry.value, i)
              ? complimentaryFreeLabel(context)
              : price > 0
                  ? _sheetPrice(context, price)
                  : null,
          trailing: _action(kioskTranslate(context, 'change', 'Change'), index),
        ));
      }
    }
    if (rows.isNotEmpty) return rows;
    return [
      _row(
        dashed: showImages,
        name: kioskTranslate(context, 'not_chosen_yet', 'Not chosen yet'),
        muted: true,
        trailing: _action(kioskTranslate(context, 'choose', 'Choose'), index),
      ),
    ];
  }

  List<Widget> _addOnRows(BuildContext context, ProductProvider picks,
      AddOnGroup group, int page, bool showImages) {
    return [
      for (final int i in _groupAddOnIndexes(product, group))
        if (i < picks.addOnActiveList.length && picks.addOnActiveList[i])
          () {
            final AddOns addon = product.addOns![i];
            final int quantity = picks.addOnQtyList[i] ?? 1;
            final Widget trash = KioskTap(
              key: ValueKey('landscape-choices-trash-$i'),
              onTap: () => kioskRemoveAddOn(context, product, picks, addon, i),
              child: SizedBox(
                width: _LandscapeChoicesSpec.stepWidth * s,
                height: _LandscapeChoicesSpec.rowHeight * s,
                child: Center(
                  child: SvgPicture.asset(Images.kioskChoicesTrash,
                      width: 15.76 * s, height: 24.26 * s),
                ),
              ),
            );
            final Widget? trailing;
            if (addon.isDefault) {
              trailing = null;
            } else if (group.isSingle && _addOnGroupRequired(group)) {
              // Can only be swapped, never emptied.
              trailing =
                  _action(kioskTranslate(context, 'change', 'Change'), page);
            } else if (!group.showsStepper(addon)) {
              trailing = trash;
            } else {
              trailing = Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  quantity > 1
                      ? _step(
                          '-', false, () => picks.setAddOnQuantity(false, i))
                      : trash,
                  SizedBox(
                    width: _LandscapeChoicesSpec.stepGap * s,
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('$quantity',
                            maxLines: 1,
                            style: _text(loewExtraBold, 24,
                                color: KioskColors.ink)),
                      ),
                    ),
                  ),
                  AddOnPlusFade(
                    canIncrement: picks.canAddMoreOfAddOn(i),
                    child: _step(
                        '+', true, () => picks.setAddOnQuantity(true, i)),
                  ),
                ],
              );
            }
            return _row(
              thumb: showImages
                  ? _OptionImageSlot(
                      image: _choiceImageUrl(_addonImageUrl(context, addon)),
                      fit: BoxFit.contain)
                  : null,
              name: (addon.name ?? '').trim(),
              price: isAddOnFree(picks, product, addon, quantity)
                  ? complimentaryFreeLabel(context)
                  : _sheetPrice(context, addon.effectivePrice),
              trailing: trailing,
            );
          }(),
    ];
  }

  Widget _row({
    Widget? thumb,
    bool dashed = false,
    required String name,
    bool muted = false,
    String? price,
    Widget? trailing,
  }) {
    final BorderRadius thumbRadius = BorderRadius.circular(8 * s);
    return Container(
      height: _LandscapeChoicesSpec.rowHeight * s,
      padding: EdgeInsets.only(left: 12 * s, right: 16 * s),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12 * s),
        border: Border.all(color: LandscapePopupSpec.borderSoft, width: s),
      ),
      child: Row(
        children: [
          if (thumb != null || dashed) ...[
            Container(
              width: 48 * s,
              height: 48 * s,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: LandscapePopupSpec.card,
                borderRadius: thumbRadius,
                border: dashed
                    ? null
                    : Border.all(
                        color: LandscapePopupSpec.borderSoft, width: s),
              ),
              foregroundDecoration: dashed
                  ? _DashedBorderDecoration(
                      color: KioskColors.choiceEmpty,
                      strokeWidth: s,
                      radius: 8 * s)
                  : null,
              child: dashed
                  ? Text('+',
                      style:
                          _text(loewMedium, 20, color: KioskColors.choiceEmpty))
                  : SizedBox(width: 40 * s, height: 40 * s, child: thumb),
            ),
            SizedBox(width: 14 * s),
          ],
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _text(loewBold, 16,
                        color: muted
                            ? LandscapePopupSpec.muted
                            : LandscapePopupSpec.ink)),
                if (price != null) ...[
                  SizedBox(height: 2 * s),
                  Text(price,
                      maxLines: 1,
                      style: _text(swiss721Light, 14,
                          color: LandscapePopupSpec.muted)),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[SizedBox(width: 14 * s), trailing],
        ],
      ),
    );
  }

  Widget _action(String label, int page) => KioskTap(
        onTap: () => onEditPage(page),
        child: Container(
          height: 35 * s,
          padding: EdgeInsets.symmetric(horizontal: 14 * s),
          decoration: BoxDecoration(
            color: LandscapePopupSpec.card,
            borderRadius: BorderRadius.circular(6 * s),
            border: Border.all(color: LandscapePopupSpec.ink, width: 1.5 * s),
          ),
          child: Center(
            widthFactor: 1,
            child: Text(label.toUpperCase(),
                maxLines: 1, style: _text(loewBold, 13)),
          ),
        ),
      );

  /// − / +. The tap area is the whole row height.
  Widget _step(String glyph, bool filled, VoidCallback onTap) => KioskTap(
        onTap: onTap,
        child: SizedBox(
          height: _LandscapeChoicesSpec.rowHeight * s,
          child: Center(
            child: Container(
              width: _LandscapeChoicesSpec.stepWidth * s,
              height: _LandscapeChoicesSpec.stepHeight * s,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: filled ? KioskColors.ink : null,
                borderRadius: BorderRadius.circular(4.73 * s),
                border: Border.all(color: KioskColors.ink, width: 0.71 * s),
              ),
              child: Text(glyph,
                  style: loewMedium.copyWith(
                    fontSize: 24 * s,
                    height: 1,
                    letterSpacing: 0,
                    color:
                        filled ? KioskChoicesSpec.plusGlyph : KioskColors.ink,
                  )),
            ),
          ),
        ),
      );
}

/// The list, a 4-wide scroll thumb beside it, and a fade while more is below.
class _LandscapeChoicesList extends StatefulWidget {
  final double s;
  final List<Widget> children;
  const _LandscapeChoicesList({required this.s, required this.children});

  @override
  State<_LandscapeChoicesList> createState() => _LandscapeChoicesListState();
}

class _LandscapeChoicesListState extends State<_LandscapeChoicesList> {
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
    final double s = widget.s;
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
                interactive: false,
                thickness: 4 * s,
                radius: Radius.circular(2 * s),
                thumbColor: KioskColors.ink,
                padding: EdgeInsets.zero,
                child: ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context)
                      .copyWith(scrollbars: false),
                  child: SingleChildScrollView(
                    controller: _controller,
                    physics: const ClampingScrollPhysics(),
                    // Back to the 544 column; the thumb sits outside it.
                    padding: EdgeInsets.only(right: 24 * s),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (int i = 0; i < widget.children.length; i++) ...[
                          if (i > 0)
                            SizedBox(height: _LandscapeChoicesSpec.gap * s),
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
          right: 24 * s,
          bottom: 0,
          height: _LandscapeChoicesSpec.fade * s,
          child: IgnorePointer(
            child: ValueListenableBuilder<bool>(
              valueListenable: _moreBelow,
              builder: (_, more, __) => more
                  ? DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            LandscapePopupSpec.card.withValues(alpha: 0),
                            LandscapePopupSpec.card,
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
