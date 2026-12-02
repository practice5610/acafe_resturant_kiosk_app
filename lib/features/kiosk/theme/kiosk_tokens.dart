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
          fontSize: size * u,
          height: height,
          letterSpacing: 0,
          color: color);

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
  static TextStyle info(double u) =>
      _s(loewBold, 28.6, u, color: Colors.white);

  /// Badge — Loew ExtraBold 30.75.
  static TextStyle badge(double u) =>
      _s(loewExtraBold, 30.75, u, color: Colors.white);

  /// Combo card title — Scotch Display Compressed Light 76, line-height 0.94.
  static TextStyle comboTitle(double u) =>
      _s(scotchDisplayCondLight, 76, u, height: 0.94);

  /// Combo card price — Swiss 721 Light 46, line-height 1.
  static TextStyle comboPrice(double u) =>
      _s(swiss721Light, 46, u, height: 1);

  /// Combo "+" — Loew ExtraBold 52.
  static TextStyle comboPlus(double u) =>
      _s(loewExtraBold, 52, u, height: 1, color: KioskColors.onInk);

  /// VIEW CART — Loew ExtraBold 62.
  static TextStyle viewCart(double u) =>
      _s(loewExtraBold, 62, u, color: KioskColors.onInk);

  /// Cart count — Loew ExtraBold 44.
  static TextStyle cartCount(double u) => _s(loewExtraBold, 44, u);
}
