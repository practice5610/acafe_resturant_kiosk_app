import 'dart:convert';

import 'package:flutter/material.dart';

/// Per-kiosk Theme overrides, as saved by admin on the device's Theme editor
/// (`devices.theme`): the menu, customize and added-to-cart screens. One set of
/// values drives portrait and landscape alike.
///
/// Sparse by design: every field is null unless the admin overrode it, and a
/// null field means "keep the kiosk's built-in look". The defaults live at the
/// style sites in the menu screen / product card, NOT here, so a device with no
/// theme renders exactly as it did before this existed.
@immutable
class KioskTheme {
  final Color? screenBg;
  final Color? sidebarBg;
  final Color? sidebarText;
  final bool? sidebarBold;
  final KioskTextTheme? name;
  final KioskTextTheme? description;
  final KioskTextTheme? price;

  // The portrait menu card's built-in text sizes (50 / 36 / 52 px on the 912-px
  // card) in the units a menu size is stored in, 300ths of the card width. The
  // landscape card scales its own texts by the ratio to these.
  static const double menuNameSize = 50 * 300 / 912;
  static const double menuDescriptionSize = 36 * 300 / 912;
  static const double menuPriceSize = 52 * 300 / 912;

  /// Add-ons, variation and cup/can steps.
  final KioskCustomizeTheme customize;

  /// "Item added to cart!"
  final KioskCartSuccessTheme cartSuccess;

  const KioskTheme({
    this.screenBg,
    this.sidebarBg,
    this.sidebarText,
    this.sidebarBold,
    this.name,
    this.description,
    this.price,
    this.customize = KioskCustomizeTheme.none,
    this.cartSuccess = KioskCartSuccessTheme.none,
  });

  static const KioskTheme none = KioskTheme();

  bool get isEmpty =>
      screenBg == null &&
      sidebarBg == null &&
      sidebarText == null &&
      sidebarBold == null &&
      name == null &&
      description == null &&
      price == null &&
      customize.isEmpty &&
      cartSuccess.isEmpty;

  /// Parse the wire/stored form. Anything malformed or unknown is dropped, so a
  /// bad value can never reach a style site. Null / non-map = no overrides.
  factory KioskTheme.fromJson(dynamic raw) {
    if (raw is String) {
      try {
        raw = jsonDecode(raw);
      } catch (_) {
        return none;
      }
    }
    if (raw is! Map) return none;
    final Map<dynamic, dynamic> screen =
        raw['screen'] is Map ? raw['screen'] as Map : const {};
    final Map<dynamic, dynamic> side =
        raw['sidebar'] is Map ? raw['sidebar'] as Map : const {};
    return KioskTheme(
      screenBg: _color(screen['bg']),
      sidebarBg: _color(side['bg']),
      sidebarText: _color(side['text']),
      sidebarBold: side['bold'] is bool ? side['bold'] as bool : null,
      name: KioskTextTheme.fromJson(raw['name']),
      description: KioskTextTheme.fromJson(raw['description']),
      price: KioskTextTheme.fromJson(raw['price']),
      customize: KioskCustomizeTheme.fromJson(raw['customize']),
      cartSuccess: KioskCartSuccessTheme.fromJson(raw['cart_success']),
    );
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> out = {};
    if (screenBg != null) out['screen'] = {'bg': _hex(screenBg!)};
    final Map<String, dynamic> side = {
      if (sidebarBg != null) 'bg': _hex(sidebarBg!),
      if (sidebarText != null) 'text': _hex(sidebarText!),
      if (sidebarBold != null) 'bold': sidebarBold,
    };
    if (side.isNotEmpty) out['sidebar'] = side;
    for (final e
        in {'name': name, 'description': description, 'price': price}.entries) {
      final Map<String, dynamic>? j = e.value?.toJson();
      if (j != null && j.isNotEmpty) out[e.key] = j;
    }
    if (!customize.isEmpty) out['customize'] = customize.toJson();
    if (!cartSuccess.isEmpty) out['cart_success'] = cartSuccess.toJson();
    return out;
  }

  @override
  bool operator ==(Object other) =>
      other is KioskTheme && jsonEncode(toJson()) == jsonEncode(other.toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;
}

/// Portrait Figma px in one theme size unit on the screens after the menu
/// (2572-px frame). A stored 21 is the sheet's 84-px product name.
const double kKioskThemeUnit = 4;

/// Colours of a part that is not a text block. [bg] fills it; [text] is
/// whatever is drawn on it (or, for a selected option, its outline and marks).
@immutable
class KioskSurfaceTheme {
  final Color? bg;
  final Color? text;
  const KioskSurfaceTheme({this.bg, this.text});

  static const KioskSurfaceTheme none = KioskSurfaceTheme();

  factory KioskSurfaceTheme.fromJson(dynamic raw) => raw is Map
      ? KioskSurfaceTheme(bg: _color(raw['bg']), text: _color(raw['text']))
      : none;

  Map<String, dynamic> toJson() => {
        if (bg != null) 'bg': _hex(bg!),
        if (text != null) 'text': _hex(text!),
      };
}

Map<String, dynamic> _groups(Map<String, KioskSurfaceTheme> surfaces,
        Map<String, KioskTextTheme?> texts) =>
    {
      for (final e in surfaces.entries)
        if (e.value.toJson().isNotEmpty) e.key: e.value.toJson(),
      for (final e in texts.entries)
        if (e.value != null) e.key: e.value!.toJson(),
    };

/// Overrides for the customize steps, portrait and landscape alike. Text sizes
/// are laid over each screen's own with [KioskTextTheme.over], so landscape
/// follows in proportion.
@immutable
class KioskCustomizeTheme {
  final Color? screenBg;

  /// Steps, the lines between them and the close / back button.
  final KioskSurfaceTheme steps;
  final KioskSurfaceTheme choices;
  final Color? optionBg;

  /// [KioskSurfaceTheme.text] is the outline, radio and quantity marks.
  final KioskSurfaceTheme optionSelected;

  final KioskTextTheme? name;
  final KioskTextTheme? description;
  final KioskTextTheme? price;
  final KioskTextTheme? title;
  final KioskTextTheme? badge;
  final KioskTextTheme? helper;
  final KioskTextTheme? optionName;
  final KioskTextTheme? optionPrice;
  final KioskTextTheme? primary;
  final KioskTextTheme? secondary;

  const KioskCustomizeTheme({
    this.screenBg,
    this.steps = KioskSurfaceTheme.none,
    this.choices = KioskSurfaceTheme.none,
    this.optionBg,
    this.optionSelected = KioskSurfaceTheme.none,
    this.name,
    this.description,
    this.price,
    this.title,
    this.badge,
    this.helper,
    this.optionName,
    this.optionPrice,
    this.primary,
    this.secondary,
  });

  static const KioskCustomizeTheme none = KioskCustomizeTheme();

  // The portrait sheet's built-in size of each text, in Figma px: what a
  // stored size is measured against. Same values as KioskTextStyles.
  static const double nameSize = 84;
  static const double descriptionSize = 50;
  static const double priceSize = 68;
  static const double titleSize = 80;
  static const double badgeSize = 43.2;
  static const double helperSize = 50;
  static const double optionNameSize = 46;
  static const double optionPriceSize = 40;
  static const double buttonSize = 72;

  factory KioskCustomizeTheme.fromJson(dynamic raw) {
    if (raw is! Map) return none;
    KioskTextTheme? text(String key) => KioskTextTheme.fromJson(raw[key]);
    KioskSurfaceTheme surface(String key) =>
        KioskSurfaceTheme.fromJson(raw[key]);
    return KioskCustomizeTheme(
      screenBg: surface('screen').bg,
      steps: surface('steps'),
      choices: surface('choices'),
      optionBg: surface('option').bg,
      optionSelected: surface('option_selected'),
      name: text('name'),
      description: text('description'),
      price: text('price'),
      title: text('title'),
      badge: text('badge'),
      helper: text('helper'),
      optionName: text('option_name'),
      optionPrice: text('option_price'),
      primary: text('primary'),
      secondary: text('secondary'),
    );
  }

  bool get isEmpty => toJson().isEmpty;

  /// A saved size or font changes how much room the texts need.
  bool get resizesText => [
        name, description, price, title, badge, helper, //
        optionName, optionPrice, primary, secondary
      ].any((t) => t?.size != null || t?.font != null);

  /// Fill of an option card. A selected card without its own colour keeps the
  /// normal card's.
  Color? cardBg({required bool selected}) =>
      (selected ? optionSelected.bg : null) ?? optionBg;

  Map<String, dynamic> toJson() => _groups({
        'screen': KioskSurfaceTheme(bg: screenBg),
        'steps': steps,
        'choices': choices,
        'option': KioskSurfaceTheme(bg: optionBg),
        'option_selected': optionSelected,
      }, {
        'name': name,
        'description': description,
        'price': price,
        'title': title,
        'badge': badge,
        'helper': helper,
        'option_name': optionName,
        'option_price': optionPrice,
        'primary': primary,
        'secondary': secondary,
      });
}

/// Overrides for the "Item added to cart!" confirmation.
@immutable
class KioskCartSuccessTheme {
  final Color? screenBg;
  final KioskTextTheme? title;
  final KioskTextTheme? subtitle;
  final KioskTextTheme? total;

  const KioskCartSuccessTheme(
      {this.screenBg, this.title, this.subtitle, this.total});

  static const KioskCartSuccessTheme none = KioskCartSuccessTheme();

  /// Built-in sizes in Figma px, as [KioskCustomizeTheme.nameSize].
  static const double titleSize = 96;
  static const double subtitleSize = 48;
  static const double totalSize = 128;

  factory KioskCartSuccessTheme.fromJson(dynamic raw) => raw is Map
      ? KioskCartSuccessTheme(
          screenBg: KioskSurfaceTheme.fromJson(raw['screen']).bg,
          title: KioskTextTheme.fromJson(raw['title']),
          subtitle: KioskTextTheme.fromJson(raw['subtitle']),
          total: KioskTextTheme.fromJson(raw['total']),
        )
      : none;

  bool get isEmpty => toJson().isEmpty;

  /// The logo is not a theme element, so it follows the background by itself:
  /// [builtIn] unless white stands out more. Whichever wins has at least 4:1.
  Color logoColor(Color builtIn) {
    final Color? bg = screenBg;
    if (bg == null) return builtIn;
    final double l = bg.computeLuminance() + 0.05;
    return 1.05 / l > l / (builtIn.computeLuminance() + 0.05)
        ? const Color(0xFFFFFFFF)
        : builtIn;
  }

  Map<String, dynamic> toJson() => _groups(
        {'screen': KioskSurfaceTheme(bg: screenBg)},
        {'title': title, 'subtitle': subtitle, 'total': total},
      );
}

/// The null-safe way to lay a text override over a built-in style: no override
/// hands back the very same style, and no background the very same widget.
extension KioskTextThemeOver on KioskTextTheme? {
  /// [reference] is the PORTRAIT built-in size of this text in Figma px. The
  /// size is applied as a ratio to it, so the same stored value scales the
  /// landscape text, whose built-in size differs, by the same proportion.
  TextStyle over(TextStyle base, double reference) {
    final KioskTextTheme? t = this;
    if (t == null) return base;
    return t.apply(base,
        scale: (base.fontSize ?? reference) * kKioskThemeUnit / reference,
        color: t.color);
  }

  /// As [over], for a menu card text: [reference] is one of
  /// [KioskTheme.menuNameSize] and its siblings.
  TextStyle overMenu(TextStyle base, double reference) =>
      this?.apply(base,
          scale: (base.fontSize ?? reference) / reference,
          color: this!.color) ??
      base;

  Widget block(Widget text) =>
      this?.bg == null ? text : ColoredBox(color: this!.bg!, child: text);

  /// The themed size in portrait Figma px, or [reference] when not themed.
  double sizeOr(double reference) =>
      this?.size == null ? reference : this!.size! * kKioskThemeUnit;
}

/// Overrides for one product text block (name / description / price).
@immutable
class KioskTextTheme {
  /// Flutter family name, always one of [kKioskThemeFonts].
  final String? font;

  /// Size in the card's 300px reference units (scaled by the card like today).
  final double? size;
  final Color? color;

  /// Background of THIS text block only -- never the whole card.
  final Color? bg;

  const KioskTextTheme({this.font, this.size, this.color, this.bg});

  static KioskTextTheme? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final dynamic f = raw['font'];
    final double? s =
        raw['size'] is num ? (raw['size'] as num).toDouble() : null;
    final t = KioskTextTheme(
      font: f is String && kKioskThemeFonts.containsKey(f) ? f : null,
      size: s != null && s >= 6 && s <= 40 ? s : null,
      color: _color(raw['color']),
      bg: _color(raw['bg']),
    );
    return t.font == null && t.size == null && t.color == null && t.bg == null
        ? null
        : t;
  }

  Map<String, dynamic> toJson() => {
        if (font != null) 'font': font,
        if (size != null) 'size': size,
        if (color != null) 'color': _hex(color!),
        if (bg != null) 'bg': _hex(bg!),
      };

  /// [base] with this block's font / size / colour laid over it. [scale] is the
  /// card's reference-to-pixel factor, so a themed size scales exactly like the
  /// built-in one. [color] is passed separately so a caller can keep its own
  /// state colour (e.g. out-of-stock grey) in charge.
  TextStyle apply(TextStyle base, {required double scale, Color? color}) {
    final List<String>? fallback =
        font == null ? null : kKioskThemeFonts[font]!.fallback;
    return base.copyWith(
      fontFamily: font == null ? null : kKioskThemeFonts[font]!.family,
      fontFamilyFallback: fallback,
      fontSize: size == null ? null : size! * scale,
      color: color,
    );
  }
}

/// A font the theme may select: the registered family and its per-glyph
/// fallback. Keys match the backend's `Device::THEME_FONTS`; a key the kiosk
/// does not know is ignored, never rendered.
class KioskThemeFont {
  final String family;
  final List<String>? fallback;
  const KioskThemeFont(this.family, [this.fallback]);
}

const Map<String, KioskThemeFont> kKioskThemeFonts = {
  'Poppins': KioskThemeFont('Poppins'),
  'Loew': KioskThemeFont('Loew'),
  // Swiss 721 has no euro sign: "€" falls back to Nunito Sans (see styles.dart).
  'Swiss721Light': KioskThemeFont('Swiss721Light', ['NunitoSans']),
  'NunitoSans': KioskThemeFont('NunitoSans'),
  'Inter': KioskThemeFont('Inter'),
  'Roboto': KioskThemeFont('Roboto'),
  'ScotchDisplay': KioskThemeFont('ScotchDisplay'),
  'ScotchDisplayCond': KioskThemeFont('ScotchDisplayCond'),
};

Color? _color(dynamic v) {
  if (v is! String || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(v)) return null;
  return Color(0xFF000000 | int.parse(v.substring(1), radix: 16));
}

String _hex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
