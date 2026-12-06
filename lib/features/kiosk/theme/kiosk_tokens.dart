// Design tokens for the PORTRAIT kiosk menu (Figma POS file, node 2660:893
// "02 Menu", a 2572-px-wide frame).
//
// The Figma file defines no variables (get_variable_defs returns {}), so every
// value below is the raw layer value read from get_design_context. Sizes are
// in Figma px and are multiplied by the screen's single unit
// `u = width / KioskSpacing.frameWidth` at the call site. Landscape does not
// use this file.
import 'package:flutter/material.dart';

import 'package:acafe_customer/utill/styles.dart';

class KioskColors {
  KioskColors._();

  /// Page background ("02 Menu" fill).
  static const Color cream = Color(0xFFF7F1DE);

  /// Category panel, product card, combo card fill.
  static const Color card = Color(0xFFFBF8EF);

  /// Category panel + product card outline.
  static const Color cardBorder = Color(0xFFDED6C2);

  /// Hairline under the product photo.
  static const Color cardDivider = Color(0xFFE8E3D6);

  static const Color ink = Color(0xFF000000);

  /// Product description.
  static const Color mutedText = Color(0xFF6E6354);

  /// Text on the black view-cart button and the "+" glyph.
  static const Color onInk = Color(0xFFFBF8EF);

  static const Color badgePopular = Color(0xFF357937);
  static const Color badgeOutOfStock = Color(0xFF595959);

  /// (i) button fill: black at 30%.
  static const Color infoFill = Color(0x4D000000);

  /// Combo / latest-item card outline: black at 25%.
  static const Color comboBorder = Color(0x40000000);

  // ---- Customize sheet (Figma 2660:1069 / 1307 / 1547 / 1792 / 2015) ----

  /// Scrim over the menu behind the sheet: black at 55%.
  static const Color scrim = Color(0x8C000000);

  /// Summary tile thumb, × chip and qty-badge outline.
  static const Color choiceBorder = Color(0xFFCCC4B0);

  /// Empty summary tile: dashed outline and "+" glyph; unselected radio ring.
  static const Color choiceEmpty = Color(0xFFB9B5A6);

  /// Empty summary tile caption.
  static const Color choiceEmptyLabel = Color(0xFF8C877A);

  /// Option price delta ("+ €0.70").
  static const Color optionPrice = Color(0xFF595959);

  /// Blocked primary button fill (existing step-flow rule: black at 25%).
  static const Color primaryDisabled = Color(0x40000000);
}

class KioskSpacing {
  KioskSpacing._();

  static const double frameWidth = 2572;

  // Page.
  static const double pageInset = 60;

  // Header.
  static const double headerTop = 130;
  static const double logoTop = 146;
  static const double logoWidth = 430;
  static const double logoHeight = 112.742;
  static const double headerButton = 124.479;
  static const double flagButton = 124;
  static const double headerButtonGap = 33.521; // 2230 - 2072 - 124.479
  static const double searchIcon = 73;
  static const double filterIcon = 80;
  static const double ruleTop = 318;
  static const double ruleHeight = 6;
  static const double searchExpandedWidth = 820;

  // Body (panel / pills / grid all start at 372).
  static const double bodyTop = 372;

  // Category panel.
  static const double panelWidth = 540;
  static const double panelBorder = 3;
  static const double panelPadTop = 18;
  static const double railItemHeight = 453.667;
  static const double railItemTextOnlyHeight = 140;
  static const double railPhoto = 290;
  static const double railPhotoTop = 26;
  static const double railLabelTop = 351.67;
  static const double railLabelWidth = 530;
  static const double railActiveInsetH = 18;
  static const double railActiveInsetV = 6;
  static const double railActiveBorder = 3;

  // Panel -> grid column gap (660 - 600).
  static const double columnGap = 60;

  // Filter pills.
  static const double pillHeight = 81.023;
  static const double pillBorder = 3.241;
  static const double pillPadLeft = 38.081;
  static const double pillPadRight = 37.27;
  static const double pillGap = 16.205;
  static const double pillsToGrid = 46.977; // 500 - 372 - 81.023

  // Product grid.
  static const double gridGap = 28;

  // Product card (912 x 1040).
  static const double cardWidth = 912;
  static const double cardHeight = 1040;
  static const double cardBorder = 3;
  static const double photoBoxHeight = 660;
  static const double photoWidth = 627.2;

  /// Uniform inner padding of the photo box. Figma has no explicit value (its
  /// photo relies on the file's transparent margin), so this is the (i)
  /// button's bottom edge: infoInset + infoSize = 32 + 52.
  static const double photoPad = infoInset + infoSize;

  /// Missing-photo icon: the allergen icon size, the card's other icon.
  static const double photoFallbackIcon = allergenIcon;
  static const double dividerTop = 664;
  static const double dividerInset = 48;
  static const double dividerHeight = 2;
  static const double nameTop = 692;
  static const double nameHeight = 64;
  static const double nameInset = 24;
  static const double descTop = 764;
  static const double descHeight = 88;
  static const double descInset = 100;
  static const double priceTop = 866;
  static const double priceHeight = 64;
  static const double allergenTop = 948;
  static const double allergenRowHeight = 60;
  static const double allergenIcon = 58;
  static const double allergenGlyph = 33.143;
  static const double allergenGap = 10;
  static const double infoSize = 52;
  static const double infoInset = 32;
  static const double badgeInset = 30;
  static const double badgePadH = 24.6;
  static const double badgePadV = 14.35;

  // Bottom bar.
  static const double barHeight = 320;
  static const double barBottom = 39; // 4530 - 4491
  static const double barFadeHeight = 301; // 4171 - 3870
  static const double barFadeSolidStop = 0.833; // (4120.8 - 3870) / 301
  static const double comboBorder = 5;
  static const double comboPadLeft = 31;
  static const double comboTitleTop = 25;
  static const double comboTitleRight = 45; // 912 - 867
  static const double comboPhotoLeft = 245;
  static const double comboPhotoWidth = 224;
  static const double comboPlus = 76;
  static const double comboPlusRight = 45; // 912 - 791 - 76
  static const double comboPlusTop = 213;
  static const double comboPriceRight = 137; // 912 - 775
  static const double comboPriceTop = 228;
  static const double cartGap = 28;
  static const double cartCount = 84;
}

/// Customize sheet geometry, Figma px inside the 2572-wide "option sheet".
/// Vertical positions are from the sheet's top edge.
class KioskSheetSpacing {
  KioskSheetSpacing._();

  /// Sheet height in the short states (1069 / 1547 / 1792): the floor.
  static const double minHeight = 2781;

  /// The sheet may grow up to the menu body's top (KioskSpacing.bodyTop),
  /// so the A/CAFÉ header stays visible behind the scrim.
  static const double maxTop = KioskSpacing.bodyTop;

  static const double inset = 100; // close, question, grid, footer buttons

  // Close button.
  static const double closeTop = 84;
  static const double close = 132;
  static const double closeBorder = 6;
  static const double closeIcon = 56;

  // Step bar (centred).
  static const double stepTop = 84;
  static const double step = 132;
  static const double stepBorder = 6;
  static const double stepGap = 48;
  static const double stepLine = 250;
  static const double stepLineHeight = 7;

  // Product header: one photo slot (1792's 560x420 at 90,238; its centre
  // matches the drink's 340-wide slot in 1069) and the info column beside it,
  // vertically centred on the photo.
  static const double photoLeft = 90;
  static const double photoTop = 238;
  static const double photoWidth = 560;
  static const double photoHeight = 420;
  static const double infoLeft = 710;
  static const double infoGap = 24;
  static const double nameBadgeGap = 28;
  static const double headerBadge = 84;
  static const double headerBadgeGlyph = 48;
  static const double headerBadgeGap = 20;

  // "Your choices" strip. The tile is the 2305:14488 component, drawn here at
  // 1.05x its original artboard size (294 vs 280 wide).
  static const double choicesLeft = 74;
  static const double choicesTop = 700;
  static const double choiceTileScale = 1.05; // overflow "+N" tile only
  static const double choiceTileWidth = 294;
  static const double choiceOverlap = 26.25;
  static const double choicePadTop = 21;
  static const double choicePadH = 5.25;
  static const double choiceThumb = 168;
  static const double choiceThumbRadius = 34.125;
  static const double choiceThumbBorder = 3;
  static const double choiceDashBorder = 3.938;
  static const double choiceImage = 136.5;
  static const double choiceLabelGap = 18.375;
  static const double choiceLabelHeight = 77.438;
  static const double choiceRemove = 57.75;
  static const double choiceRemoveIcon = 26.25;
  static const double choiceRemoveLeft = 128.63;
  static const double choiceRemoveTop = -18.38;
  static const double choiceRemoveHitSlop = 24; // extra tap area round the ×
  static const double choiceQty = 64;
  // 2660:1529 at (786.5, 833) vs its thumb at (672.5, 721).
  static const double choiceQtyLeft = 114;
  static const double choiceQtyTop = 112;

  // Step body: question block, then the options grid.
  static const double bodyTop = 1025;
  static const double questionPillGap = 32;
  static const double questionHelperGap = 14;
  static const double pillBorder = 3.6;
  static const double pillPadH = 42;
  static const double pillPadV = 18;
  static const double pillRadius = 89;
  static const double gridTop = 1235;
  static const double gridGap = 28;
  static const double gridToFooter = 46; // 2997 -> 3043 in 2015

  // Compact option tile (3 across).
  static const double tileColumns = 3;
  static const double tileWidth = 772;
  static const double tileHeight = 330;
  static const double tileRadius = 45;
  static const double tileBorder = 3;
  static const double tileBorderSelected = 4;
  static const double tilePadH = 86;
  static const double tilePadBottom = 32;
  static const double tileTextGap = 8;
  static const double tilePriceRow = 48;
  static const double tileAllergenTop = 212;
  static const double tileAllergen = 64;
  static const double tileAllergenGlyph = 36.571;
  static const double tileAllergenGap = 10;
  static const double tileCounterZone = 110;
  static const double tileSign = 44;
  static const double tileQtyBadge = 64;
  static const double tileQtyBadgeTop = -18;
  static const double tileQtyBadgeRight = -12; // 720 + 64 - 772

  // IMAGE grid (Figma 2675:3799 "03a Add extras, with photos"): used for
  // a whole group when any of its options has art.
  static const double imageTileColumns = 4;
  static const double imageTileWidth = 572;
  static const double imageTileHeight = 420;
  static const double imagePhotoLeft = 136;
  static const double imagePhotoTop = 20;
  static const double imagePhotoWidth = 300;
  static const double imagePhotoHeight = 190;
  static const double imageTextTop = 214;
  static const double imageTextPadTop = 20;
  static const double imageTextPadH = 18;
  static const double imageTextGap = 6;
  static const double imageAllergen = 56;
  static const double imageAllergenGlyph = 32; // 36.571 x 56/64 instance scale
  static const double imageCounterZone = 120;
  static const double imageSignInset = 32; // from the tile edge, both sides

  // Glyph placement compensation, MEASURED against 1:1 Figma exports of
  // 2675:3995 / 2675:4236: with identical line boxes, Flutter draws Swiss 721
  // Light 0.1em lower and Loew 0.04em higher than Figma does (font-metric
  // difference between the two renderers). Applied as a paint-only
  // translation to the option-tile label / price; layout is untouched.
  static const double swissGlyphShiftEm = -0.1;
  static const double loewGlyphShiftEm = 0.04;

  // Summary strip overflow (2675:4039 "03a-1 More than 7 choices"): seven
  // tiles, then "+N MORE".
  static const int choicesMaxVisible = 8;

  // Large image card (cup / can, 2 across).
  static const double cardColumns = 2;
  static const double cardWidth = 1172;
  static const double cardHeight = 860;
  static const double cardPhotoWidth = 500;
  static const double cardPhotoHeight = 600;
  static const double cardLabelGap = 48;
  static const double radio = 52;
  static const double radioInset = 32;

  // Footer.
  static const double footerHeight = 336;
  static const double footerButtonTop = 10;
  static const double buttonHeight = 252;
  static const double buttonGap = 28;
  static const double buttonRadius = 30;
  static const double previousBorder = 8;
}

/// Portrait "Your choices" popup (Figma 2657:1611), in artboard px. Fill is
/// [KioskColors.card].
class KioskChoicesSpec {
  KioskChoicesSpec._();

  static const Color ink = Color(0xFF0D0D0D);
  static const Color text = Color(0xFF1F1F1F);
  static const Color line = Color(0xFFDED9C7);
  static const Color rowFill = Color(0xFFFAF9F7);
  static const Color price = Color(0xFF6B6B6B);
  static const Color scrollTrack = Color(0xFFDED8C6);
  static const Color doneLabel = Color(0xFFFAF9F5);
  static const Color plusGlyph = Color(0xFFF3F3DD);
  static const Color buttonFill = Colors.white;

  /// Black at 50%.
  static const Color scrim = Color(0x80000000);
  static const Duration transition = Duration(milliseconds: 260);

  static const double width = 2078;
  static const double height = 2352;
  static const double border = 6;
  static const double radius = 30;
  static const double padding = 96;
  static const double gap = 56;
  static const double innerWidth = 1874;

  // Header. The circle art is 157: its 8px stroke straddles the 141 box.
  static const double headerHeight = 141;
  static const double back = 141;
  static const double backLeft = 4;
  static const double backArt = 157;
  static const double chevronLeft = 51;
  static const double chevronTop = 43;
  static const double chevronWidth = 34.981;
  static const double chevronHeight = 58.363;
  static const double titleTop = 27.5;

  // Scroll area.
  static const double scrollHeight = 1643;
  static const double rowWidth = 1836;
  static const double sectionGap = 24;
  static const double divider = 4;
  static const double scrollbar = 16;
  static const double scrollbarRadius = 9;
  static const double fadeHeight = 221;

  // Row.
  static const double rowHeight = 182;
  static const double rowBorder = 3;
  static const double rowRadius = 24;
  static const double rowPadLeft = 28;
  static const double rowPadRight = 48;
  static const double rowPadV = 28;
  static const double rowGap = 24;
  static const double thumb = 120;
  static const double thumbImage = 100;
  static const double textGap = 8;

  // CHANGE / CHOOSE.
  static const double actionHeight = 84;
  static const double actionBorder = 2.5;
  static const double actionRadius = 16;
  static const double actionPadH = 40;

  // Quantity 1: trash, number, + (291.61 wide).
  static const double trashWidth = 34.146;
  static const double trashHeight = 52.585;
  static const double trashTop = 15.71;
  static const double singleQtyLeft = 114.73;
  static const double singleQtyWidth = 27.317;
  static const double singlePlusLeft = 189.17;
  static const double singleButtonWidth = 102.439;
  static const double singleButtonRadius = 10.244;
  static const double singleGlyph = 65.561;
  static const double singleWidth = 291.61;

  // Quantity 2+: -, number, + (335.55 wide).
  static const double stepButtonWidth = 104.968;
  static const double stepButtonRadius = 10.497;
  static const double stepQtyWidth = 125.614;
  static const double stepGlyph = 67.18;
  static const double stepWidth = 335.55;

  static const double buttonHeight = 77.854;
  static const double buttonTop = 3.07;
  static const double buttonBorder = 1.575;
  static const double counterHeight = 84;

  // DONE.
  static const double doneHeight = 252;
}

class KioskRadius {
  KioskRadius._();

  static const double panel = 35;
  static const double card = 35;
  static const double banner = 35;
  static const double bar = 35;
  static const double railActive = 28;
  static const double pill = 80.212;
  static const double badgePopular = 8.2;
  static const double badgePill = 999;
  static const double sheet = 80; // top corners only
}

class KioskShadows {
  KioskShadows._();

  /// The Figma frame uses outlines, not drop shadows, on every surface.
  static const List<BoxShadow> none = <BoxShadow>[];
}

/// One style per Figma text layer, sized by the screen unit [u].
/// Letter spacing is pinned to 0: Figma has none, and Material would add some.
class KioskTextStyles {
  KioskTextStyles._();

  static TextStyle _s(TextStyle base, double size, double u,
          {Color color = KioskColors.ink, double? height}) =>
      base.copyWith(
          fontSize: size * u, height: height, letterSpacing: 0, color: color);

  /// category label — Loew ExtraBold 34.
  static TextStyle railLabel(double u) => _s(loewExtraBold, 34, u);

  /// Pills — Loew Medium 38.891, line-height 1.
  static TextStyle pill(double u, {required bool selected}) =>
      _s(loewMedium, 38.891, u,
          height: 1, color: selected ? Colors.white : KioskColors.ink);

  /// card title — Loew ExtraBold 50.
  static TextStyle cardName(double u) => _s(loewExtraBold, 50, u);

  /// card description — Swiss 721 Light 36, line-height 1.18.
  static TextStyle cardDescription(double u) =>
      _s(swiss721Light, 36, u, height: 1.18, color: KioskColors.mutedText);

  /// card price — Loew Medium 52.
  static TextStyle cardPrice(double u) => _s(loewMedium, 52, u);

  /// Info "i" — Loew Bold 28.6.
  static TextStyle info(double u) => _s(loewBold, 28.6, u, color: Colors.white);

  /// Badge — Loew ExtraBold 30.75.
  static TextStyle badge(double u) =>
      _s(loewExtraBold, 30.75, u, color: Colors.white);

  /// Combo card title — Scotch Display Compressed Light 76, line-height 0.94.
  static TextStyle comboTitle(double u) =>
      _s(scotchDisplayCondLight, 76, u, height: 0.94);

  /// Combo card price — Swiss 721 Light 46, line-height 1.
  static TextStyle comboPrice(double u) => _s(swiss721Light, 46, u, height: 1);

  /// Combo "+" — Loew ExtraBold 52.
  static TextStyle comboPlus(double u) =>
      _s(loewExtraBold, 52, u, height: 1, color: KioskColors.onInk);

  /// VIEW CART — Loew ExtraBold 62.
  static TextStyle viewCart(double u) =>
      _s(loewExtraBold, 62, u, color: KioskColors.onInk);

  /// Cart count — Loew ExtraBold 44.
  static TextStyle cartCount(double u) => _s(loewExtraBold, 44, u);

  // ---- Customize sheet ----

  /// Product name — Loew ExtraBold 84.
  static TextStyle sheetName(double u) => _s(loewExtraBold, 84, u);

  /// Product description — Swiss 721 Light 50.
  static TextStyle sheetDescription(double u) => _s(swiss721Light, 50, u);

  /// Product price — Loew ExtraBold 68.
  static TextStyle sheetPrice(double u) => _s(loewExtraBold, 68, u);

  /// Summary tile caption — Loew Medium 36.75 (filled, black) / Loew Bold
  /// #8C877A (empty), line-height 1.05.
  static TextStyle choiceLabel(double u, {required bool filled}) => filled
      ? _s(loewMedium, 36.75, u, height: 1.05)
      : _s(loewBold, 36.75, u,
          height: 1.05, color: KioskColors.choiceEmptyLabel);

  /// Empty summary tile "+" — Loew Medium 73.5, #B9B5A6.
  static TextStyle choicePlus(double u) =>
      _s(loewMedium, 73.5, u, height: 1, color: KioskColors.choiceEmpty);

  /// Summary tile qty — Loew Bold 37.647.
  static TextStyle choiceQty(double u) => _s(loewBold, 37.647, u);

  /// Step numeral — Loew ExtraBold 64.
  static TextStyle stepNumber(double u, {required bool filled}) =>
      _s(loewExtraBold, 64, u,
          color: filled ? KioskColors.onInk : KioskColors.ink);

  /// Question — Loew ExtraBold 80.
  static TextStyle question(double u) => _s(loewExtraBold, 80, u);

  /// OPTIONAL / REQUIRED pill — Loew Medium 43.2.
  static TextStyle requirementPill(double u) => _s(loewMedium, 43.2, u);

  /// Helper line ("Choose up to 1") — Swiss 721 Light 50.
  static TextStyle helper(double u) => _s(swiss721Light, 50, u);

  /// Image-grid option label — Loew ExtraBold 40, line-height 1.02.
  static TextStyle imageOptionLabel(double u) =>
      _s(loewExtraBold, 40, u, height: 1.02);

  /// Summary "+N" — Loew ExtraBold 57.75.
  static TextStyle choiceMore(double u) =>
      _s(loewExtraBold, 57.75, u, height: 1);

  /// Option label — Loew ExtraBold 46, line-height 1.02.
  static TextStyle optionLabel(double u) =>
      _s(loewExtraBold, 46, u, height: 1.02);

  /// Option price — Swiss 721 Light 40, #595959.
  static TextStyle optionPrice(double u) =>
      _s(swiss721Light, 40, u, color: KioskColors.optionPrice);

  /// Option qty badge — Loew Bold 36 on black.
  static TextStyle optionQty(double u) =>
      _s(loewBold, 36, u, color: KioskColors.onInk);

  /// Large card label (Cup / Can) — Loew Bold 56.
  static TextStyle cardLabel(double u) => _s(loewBold, 56, u);

  /// PREVIOUS — Loew Bold 72.
  // ---- "Your choices" popup (Figma 2657:1611) ----

  static TextStyle popupTitle(double u) =>
      _s(loewExtraBold, 72, u, height: 1.2, color: KioskChoicesSpec.ink);

  static TextStyle popupSection(double u) =>
      _s(loewBold, 40, u, height: 1.2, color: KioskChoicesSpec.text);

  static TextStyle popupRowName(double u) =>
      _s(loewBold, 40, u, height: 1.2, color: KioskChoicesSpec.text);

  static TextStyle popupRowPrice(double u) =>
      _s(loewRegular, 34, u, height: 1.2, color: KioskChoicesSpec.price);

  static TextStyle popupAction(double u) =>
      _s(loewExtraBold, 36, u, height: 1.2, color: KioskChoicesSpec.ink);

  static TextStyle popupEmptyPlus(double u) =>
      // legibility: decorative "+" inside the dashed empty thumb
      _s(loewMedium, 56, u, height: 1.2, color: KioskChoicesSpec.line);

  static TextStyle popupQty(double u, double size) =>
      _s(loewExtraBold, size, u, height: 1);

  static TextStyle popupStepGlyph(double u, double size,
          {required bool filled}) =>
      _s(loewExtraBold, size, u,
          height: 1,
          color: filled ? KioskChoicesSpec.plusGlyph : KioskChoicesSpec.ink);

  static TextStyle popupDone(double u) =>
      _s(loewExtraBold, 64, u, height: 1.2, color: KioskChoicesSpec.doneLabel);

  static TextStyle previous(double u) => _s(loewBold, 72, u);

  /// NEXT / ADD TO CART — Loew ExtraBold 72, cream.
  static TextStyle primary(double u) =>
      _s(loewExtraBold, 72, u, color: KioskColors.onInk);
}
