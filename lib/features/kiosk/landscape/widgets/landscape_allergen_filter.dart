import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:acafe_customer/features/kiosk/domain/kiosk_allergen.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_translate.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_popup.dart';
import 'package:acafe_customer/utill/images.dart';
import 'package:acafe_customer/utill/styles.dart';

// ===========================================================================
// Landscape "Filter by allergen" pop-up — Figma POS node 2780:5413
// (`allergen-filter-popup - Nuts selected`), 750 x 757 on the 1366x1024 base.
// This is THE filter of the landscape menu: the header's filter button opens
// it and nothing else (no sort / price / tag sheet).
//
//   card     750 wide, #fbf8ef, radius 24, 34.65 side padding
//   close    51 circle at (40, 54)
//   title    Loew ExtraBold 26 at y 63.87
//   sub      Swiss 721 Light 18 / 1.2, #73736e, 503 wide
//   hide row 49.45 high: "Hide:" + one removable chip per ticked allergen
//   rule     1.44, #ded9c7
//   rows     69 high, white, 1px #ded8c6, radius 12, gap 8.66
//   apply    60 high, ink, radius 10
//
// The selection lives in [KioskAllergenPreferences], the same per-order
// memory the portrait popup writes, so the menu grid, the customize notice
// and the next-customer reset all keep working unchanged. Only the artwork
// and colours here are this frame's own.
// ===========================================================================

const double _kCardWidth = 750;
const double _kCardRadius = 24;
const double _kPadX = 34.649;
const double _kPadY = 63.868;
const double _kSectionGap = 23.099;
const double _kCloseLeft = 40;
const double _kCloseTop = 54;

const double _kTitleSize = 26;
const double _kTitleHeight = 31;
const double _kSubtitleSize = 18;
const double _kSubtitleWidth = 503.128;

const double _kGap = 8.662;
const double _kRowPadX = 17.324;
const double _kHideRowHeight = 49.447;
const double _kHideLabelSize = 14.437;
const double _kRuleWidth = 1.4437;

const double _kChipHeight = 34.649;
const double _kChipBorder = 1.083;
const double _kChipPadLeft = 4.331;
const double _kChipPadRight = 10.106;
const double _kChipGap = 5.775;
const double _kChipIcon = 25.987;
const double _kChipRemove = 12.993;

const double _kRowHeight = 69;
const double _kRowRadius = 12;
const double _kIconCircle = 30.318;
const double _kLabelSize = 16;
const double _kCheckbox = 23.46;
const double _kCheckboxRadius = 4.512;
const double _kCheckboxBorder = 0.902;
const double _kCheck = 16.918;

const double _kApplyHeight = 60;
const double _kApplyRadius = 10;

const Color _kRule = Color(0xFFDED9C7);
const Color _kHideLabel = Color(0xFF1F1F1F);

/// How one allergen is drawn in this frame: its circle colour, its glyph and
/// the glyph's size inside the 30.3 circle (the chip scales both down).
class _Art {
  final Color swatch;
  final String icon;
  final Size glyph;

  /// Label override for this frame ("Dairy", "Soy"); null = the shared
  /// allergen name.
  final String? labelKey;
  final String? label;
  const _Art(this.swatch, this.icon, this.glyph, {this.labelKey, this.label});
}

const Map<KioskAllergen, _Art> _kArt = <KioskAllergen, _Art>{
  KioskAllergen.egg: _Art(Color(0xFFE28F3D), Images.landscapeAllergenEggSvg,
      Size(17.324, 17.324)),
  KioskAllergen.gluten: _Art(Color(0xFFD36140),
      Images.landscapeAllergenGlutenSvg, Size(17.324, 17.324)),
  KioskAllergen.milk: _Art(Color(0xFF8B5E3C), Images.landscapeAllergenMilkSvg,
      Size(17.324, 17.324),
      labelKey: 'landscape_allergen_milk', label: 'Dairy'),
  KioskAllergen.nuts: _Art(Color(0xFFC24F54), Images.landscapeAllergenNutsSvg,
      Size(15.126, 15.682)),
  KioskAllergen.soybeans: _Art(Color(0xFF529B58),
      Images.landscapeAllergenSoySvg, Size(16.603, 17.006),
      labelKey: 'landscape_allergen_soy', label: 'Soy'),
};

String _labelFor(BuildContext context, KioskAllergen allergen) {
  final _Art art = _kArt[allergen]!;
  return kioskTranslate(
    context,
    art.labelKey ?? allergen.translationKey,
    art.label ?? allergen.label,
  );
}

/// Opens the landscape allergen filter over the menu.
///
/// Returns true when the customer tapped APPLY FILTERS (the menu re-filters at
/// once), false when they closed it — close button, scrim or back — in which
/// case nothing changes. Either way it counts as "asked" for this order, like
/// the portrait popup, so it does not reopen on the next product tap.
Future<bool> showLandscapeAllergenFilter(
  BuildContext context, {
  required double s,
}) async {
  final Set<KioskAllergen>? picked =
      await showLandscapePopup<Set<KioskAllergen>>(
    context,
    label: 'Filter by allergen',
    builder: (context) => LandscapeAllergenFilterCard(
      s: s,
      initialSelection: KioskAllergenPreferences.instance.avoided,
      onApply: (selection) => Navigator.of(context).pop(selection),
      onClose: () => Navigator.of(context).pop(),
    ),
  );
  if (picked == null) {
    KioskAllergenPreferences.instance.markAsked();
    return false;
  }
  KioskAllergenPreferences.instance.applySelection(picked);
  return true;
}

/// The card itself. Holds the pending ticks; nothing reaches the menu until
/// [onApply]. Public so widget tests can drive it without a route.
class LandscapeAllergenFilterCard extends StatefulWidget {
  final double s;
  final Set<KioskAllergen> initialSelection;
  final ValueChanged<Set<KioskAllergen>> onApply;
  final VoidCallback onClose;

  const LandscapeAllergenFilterCard({
    super.key,
    this.s = 1,
    this.initialSelection = const <KioskAllergen>{},
    required this.onApply,
    required this.onClose,
  });

  static const Key applyKey = ValueKey<String>('landscape-allergen-apply');
  static Key rowKey(KioskAllergen a) =>
      ValueKey<String>('landscape-allergen-row-${a.name}');
  static Key chipKey(KioskAllergen a) =>
      ValueKey<String>('landscape-allergen-chip-${a.name}');

  @override
  State<LandscapeAllergenFilterCard> createState() =>
      _LandscapeAllergenFilterCardState();
}

class _LandscapeAllergenFilterCardState
    extends State<LandscapeAllergenFilterCard> {
  late final Set<KioskAllergen> _selected = <KioskAllergen>{
    ...widget.initialSelection,
  };

  void _toggle(KioskAllergen allergen) {
    setState(() {
      if (!_selected.remove(allergen)) _selected.add(allergen);
    });
  }

  @override
  Widget build(BuildContext context) {
    final double s = widget.s;
    // Enum order, not tap order, so chips and rows always line up.
    final List<KioskAllergen> hidden =
        KioskAllergen.values.where(_selected.contains).toList();

    return Material(
      color: LandscapePopupSpec.card,
      borderRadius: BorderRadius.circular(_kCardRadius * s),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: _kCardWidth * s,
        child: Stack(
          children: [
            Padding(
              padding: EdgeInsets.symmetric(
                  horizontal: _kPadX * s, vertical: _kPadY * s),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: _kTitleHeight * s,
                    // Clear of the close button on both sides, so the title
                    // stays centred on the card.
                    width: (_kCardWidth -
                            2 * (_kCloseLeft + LandscapePopupSpec.closeSize + 12)) *
                        s,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        kioskTranslate(context, 'landscape_allergen_title',
                            'Filter by allergen'),
                        maxLines: 1,
                        style: loewExtraBold.copyWith(
                          fontSize: _kTitleSize * s,
                          height: 1.19,
                          color: LandscapePopupSpec.ink,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: _kSectionGap * s),
                  SizedBox(
                    width: _kSubtitleWidth * s,
                    child: Text(
                      kioskTranslate(
                        context,
                        'landscape_allergen_subtitle',
                        'Tick everything you want to avoid. We hide it from the menu.',
                      ),
                      textAlign: TextAlign.center,
                      style: swiss721Light.copyWith(
                        fontSize: _kSubtitleSize * s,
                        height: 1.2,
                        color: LandscapePopupSpec.muted,
                      ),
                    ),
                  ),
                  SizedBox(height: _kSectionGap * s),
                  _HideRow(s: s, hidden: hidden, onRemove: _toggle),
                  SizedBox(height: _kGap * s),
                  Container(
                    height: (_kRuleWidth * s).clamp(1.0, 2.0),
                    color: _kRule,
                  ),
                  for (final KioskAllergen allergen
                      in KioskAllergen.values) ...[
                    SizedBox(height: _kGap * s),
                    _AllergenRow(
                      key: LandscapeAllergenFilterCard.rowKey(allergen),
                      s: s,
                      allergen: allergen,
                      selected: _selected.contains(allergen),
                      onTap: () => _toggle(allergen),
                    ),
                  ],
                  SizedBox(height: _kSectionGap * s),
                  _ApplyButton(
                    s: s,
                    onTap: () =>
                        widget.onApply(<KioskAllergen>{..._selected}),
                  ),
                ],
              ),
            ),
            Positioned(
              left: _kCloseLeft * s,
              top: _kCloseTop * s,
              child: LandscapePopupClose(s: s, onTap: widget.onClose),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Hide:" followed by one chip per ticked allergen. Always present, so the
/// card does not change height as boxes are ticked; with more chips than fit
/// the strip scrolls sideways.
class _HideRow extends StatelessWidget {
  final double s;
  final List<KioskAllergen> hidden;
  final ValueChanged<KioskAllergen> onRemove;
  const _HideRow({
    required this.s,
    required this.hidden,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _kHideRowHeight * s,
      child: Padding(
        padding: EdgeInsets.only(left: _kRowPadX * s),
        child: Row(
          children: [
            Text(
              kioskTranslate(context, 'landscape_allergen_hide', 'Hide:'),
              style: loewBold.copyWith(
                fontSize: _kHideLabelSize * s,
                height: 1.19,
                color: _kHideLabel,
              ),
            ),
            SizedBox(width: _kGap * s),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.only(right: _kRowPadX * s),
                child: Row(
                  children: [
                    for (int i = 0; i < hidden.length; i++) ...[
                      if (i > 0) SizedBox(width: _kGap * s),
                      _HideChip(
                        key: LandscapeAllergenFilterCard.chipKey(hidden[i]),
                        s: s,
                        allergen: hidden[i],
                        onRemove: () => onRemove(hidden[i]),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HideChip extends StatelessWidget {
  final double s;
  final KioskAllergen allergen;
  final VoidCallback onRemove;
  const _HideChip({
    super.key,
    required this.s,
    required this.allergen,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final String label = _labelFor(context, allergen);
    // The whole chip removes, not just its 13px ×: that glyph alone is far
    // too small a target for a finger.
    return LandscapePressable(
      onTap: onRemove,
      semanticLabel: label,
      child: Container(
        height: _kChipHeight * s,
        padding: EdgeInsets.only(
            left: _kChipPadLeft * s, right: _kChipPadRight * s),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(_kChipHeight * s / 2),
          border: Border.all(
            color: Colors.black,
            width: (_kChipBorder * s).clamp(1.0, 2.0),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _AllergenIcon(s: s, allergen: allergen, diameter: _kChipIcon),
            SizedBox(width: _kChipGap * s),
            Text(
              label.toUpperCase(),
              style: loewExtraBold.copyWith(
                fontSize: _kHideLabelSize * s,
                height: 1.19,
                color: Colors.black,
              ),
            ),
            SizedBox(width: _kChipGap * s),
            SvgPicture.asset(
              Images.landscapeChipRemoveSvg,
              width: _kChipRemove * s,
              height: _kChipRemove * s,
            ),
          ],
        ),
      ),
    );
  }
}

/// The allergen's glyph on its colour circle. [diameter] is the circle at
/// design scale; the glyph keeps its proportion to the 30.3 row circle.
class _AllergenIcon extends StatelessWidget {
  final double s;
  final KioskAllergen allergen;
  final double diameter;
  const _AllergenIcon({
    required this.s,
    required this.allergen,
    this.diameter = _kIconCircle,
  });

  @override
  Widget build(BuildContext context) {
    final _Art art = _kArt[allergen]!;
    final double k = s * diameter / _kIconCircle;
    return Container(
      width: diameter * s,
      height: diameter * s,
      decoration: BoxDecoration(color: art.swatch, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: SvgPicture.asset(
        art.icon,
        width: art.glyph.width * k,
        height: art.glyph.height * k,
      ),
    );
  }
}

class _AllergenRow extends StatelessWidget {
  final double s;
  final KioskAllergen allergen;
  final bool selected;
  final VoidCallback onTap;
  const _AllergenRow({
    super.key,
    required this.s,
    required this.allergen,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final String label = _labelFor(context, allergen);
    return LandscapePressable(
      onTap: onTap,
      semanticLabel: label,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        height: _kRowHeight * s,
        padding: EdgeInsets.symmetric(horizontal: _kRowPadX * s),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(_kRowRadius * s),
          border: Border.all(color: LandscapePopupSpec.borderSoft),
          // The ticked row lifts slightly off the card.
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: selected ? 0.08 : 0),
              offset: Offset(0, 2.166 * s),
              blurRadius: 2.887 * s,
            ),
          ],
        ),
        child: Row(
          children: [
            _AllergenIcon(s: s, allergen: allergen),
            SizedBox(width: _kGap * s),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: loewBold.copyWith(
                  fontSize: _kLabelSize * s,
                  height: 1.19,
                  color: LandscapePopupSpec.ink,
                ),
              ),
            ),
            SizedBox(width: _kGap * s),
            _Checkbox(s: s, checked: selected),
          ],
        ),
      ),
    );
  }
}

class _Checkbox extends StatelessWidget {
  final double s;
  final bool checked;
  const _Checkbox({required this.s, required this.checked});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      width: _kCheckbox * s,
      height: _kCheckbox * s,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: checked ? LandscapePopupSpec.ink : Colors.white,
        borderRadius: BorderRadius.circular(_kCheckboxRadius * s),
        border: Border.all(
          color: LandscapePopupSpec.ink,
          width: (_kCheckboxBorder * s).clamp(0.9, 2.0),
        ),
      ),
      child: checked
          ? SvgPicture.asset(
              Images.allergenCheckSvg,
              width: _kCheck * s,
              height: _kCheck * s,
            )
          : null,
    );
  }
}

class _ApplyButton extends StatelessWidget {
  final double s;
  final VoidCallback onTap;
  const _ApplyButton({required this.s, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return LandscapePressable(
      key: LandscapeAllergenFilterCard.applyKey,
      onTap: onTap,
      child: Container(
        height: _kApplyHeight * s,
        alignment: Alignment.center,
        padding: EdgeInsets.symmetric(horizontal: 12 * s),
        decoration: BoxDecoration(
          color: LandscapePopupSpec.ink,
          borderRadius: BorderRadius.circular(_kApplyRadius * s),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.15),
              offset: Offset(0, 5.053 * s),
              blurRadius: 5.053 * s,
            ),
          ],
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            kioskTranslate(context, 'allergen_apply_filters', 'APPLY FILTERS')
                .toUpperCase(),
            maxLines: 1,
            style: loewBold.copyWith(
              fontSize: _kLabelSize * s,
              height: 1.19,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
