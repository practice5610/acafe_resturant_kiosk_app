import 'package:flutter/material.dart';

/// Landscape menu (Figma 2780:250 "02a Menu, order with items", 1366 x 1024).
///
/// Raw Figma px; every size is multiplied by the screen's `LandscapeMetrics`
/// scale at the call site. Horizontal positions on the menu side are insets
/// from the edge the element belongs to, so a wider window stretches the grid
/// and nothing else.
///
/// Columns at 1366 wide: 18 margin, rail 150 (11.0%), 12 gap, grid 824
/// (60.3%), 12 gap, order panel 350 (25.6%). Figma: grid 786, then a 50 gap. The rail and the panel keep their
/// scaled Figma widths; the grid takes everything in between, split into three
/// equal cards (about 267 each at 1366; Figma draws two cards of 387 in that width).
class LandscapeMenuSpec {
  LandscapeMenuSpec._();

  // Colours.
  static const Color page = Color(0xFFF7F1DE);
  static const Color surface = Color(0xFFFBF8EF);
  static const Color railBorder = Color(0xFFDED6C2);
  static const Color panelBorder = Color(0xFFDED8C6);
  static const Color itemBorder = Color(0xFFDED9CC);
  static const Color ink = Color(0xFF0D0D0D);
  static const Color cancelText = Color(0xFF73736E);
  static const Color modifierText = Color(0xFF404040);
  static const Color noteHint = Color(0xFF808080);
  static const Color comboPrice = Color(0xFF6B6B6B);
  static const Color plusGlyph = Color(0xFFF3F3DD);

  // Header.
  static const double bodyTop = 135;
  static const double logoLeft = 40;
  static const double logoTop = 35;
  static const double logoWidth = 170.201;
  static const double logoHeight = 44.625;
  static const double circle = 49.792;
  static const double flag = 49.6;
  static const double circleTop = 31.5;
  static const double searchTop = 33.1;
  static const double ringStroke = 2.4; // drawn outside the circle
  static const double flagStroke = 2;
  static const double searchIcon = 29.2;
  static const double filterIcon = 32;
  static const double headerRight = 30; // 1016 - 986
  static const double filterRight = 94.608; // 1016 - 871.6 - 49.792
  static const double searchRight = 159.408; // 1016 - 806.8 - 49.792
  static const double searchExpandedWidth = 340;
  static const double ruleTop = 115;
  static const double ruleHeight = 2;

  // Category rail.
  static const double railLeft = 18;
  static const double railWidth = 150;
  static const double railBottom = 13; // 1024 - 1011
  static const double railRadius = 14;
  static const double railBorderWidth = 1.5;
  static const double railInset = 3.5;
  static const double railItemHeight = 92;
  static const double railItemTextOnlyHeight = 44;

  /// Figma stacks the items from the panel's very edge with a gap of 6. The
  /// first category is the one selected on opening, and its box would sit on
  /// the panel outline there, so the list is inset like its sides and the gap
  /// gives those px back: nine categories still fill the panel exactly.
  static const double railItemGap = 4.75;
  static const double railItemRadius = 10;
  static const double railImageTop = 8;
  static const double railImageWidth = 112;
  static const double railImageHeight = 50;
  static const double railImagePadV = 3; // visible photo is ~44 of the 50
  static const double railLabelWidth = 128;

  // Grid column.
  static const double gridLeft = 180;
  // Figma leaves 50 here (1016 - 966); closed to the rail-side gap on request,
  // so the cards run up to the order panel.
  static const double gridRight = 12;
  static const double gridGap = 12;
  static const double pillsToGrid = 12.483; // 182 - 135 - 34.517
  static const double bannerRadius = 11.331;
  static const double fadeHeight = 140;
  // Not in Figma (its frame is the unscrolled state): the dissolve under the
  // pills once the grid is scrolled, below the kept pillsToGrid gap.
  static const double topFadeHeight = 28;

  // Order panel.
  static const double panelWidth = 350;
}
