import 'package:flutter/material.dart';

/// Filter pill look (POPULAR … CEREMONIAL) of the landscape menu, Figma
/// 2780:322: 34.517 high, 1.381 black outline, full pill, transparent fill;
/// selected = black fill with white text. Expressed in units of its font size
/// (16.568). The portrait menu has its own tokens (kiosk_tokens.dart).
class KioskFilterChipStyle {
  KioskFilterChipStyle._();

  static const Color ink = Colors.black;
  static const Color selectedText = Colors.white;

  /// Figma font size; the proportions below are expressed against it.
  static const double refFont = 16.568;

  static double height(double fontSize) => 34.517 * fontSize / refFont;

  static EdgeInsets padding(double fontSize) => EdgeInsets.only(
      left: 16.223 * fontSize / refFont, right: 15.878 * fontSize / refFont);

  static double gap(double fontSize) => 6.903 * fontSize / refFont;

  static BoxDecoration decoration({
    required bool selected,
    required double fontSize,
  }) =>
      BoxDecoration(
        color: selected ? ink : Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        // Figma draws this outline outside the 34.517-high box.
        border: Border.all(
          color: ink,
          width: 1.381 * fontSize / refFont,
          strokeAlign: BorderSide.strokeAlignOutside,
        ),
      );

  static Color textColor(bool selected) => selected ? selectedText : ink;
}
