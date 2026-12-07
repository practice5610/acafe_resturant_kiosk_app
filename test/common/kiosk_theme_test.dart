import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:acafe_customer/common/models/kiosk_theme.dart';

void main() {
  test('null / junk / {} all read as the built-in look', () {
    expect(KioskTheme.fromJson(null).isEmpty, isTrue);
    expect(KioskTheme.fromJson('not json').isEmpty, isTrue);
    expect(KioskTheme.fromJson(<String, dynamic>{}).isEmpty, isTrue);
    expect(KioskTheme.fromJson(<String, dynamic>{}), KioskTheme.none);
  });

  test('parses valid overrides and drops invalid ones', () {
    final t = KioskTheme.fromJson({
      'screen': {'bg': '#112233'},
      'sidebar': {'bg': 'red', 'text': '#FFFFFF', 'bold': true},
      'name': {'font': 'Inter', 'size': 18, 'color': '#FF0000', 'bg': '#000000'},
      'price': {'font': 'Rubik', 'size': 99}, // unknown font, out of range
      'description': {'font': 'Swiss721Light'},
    });
    expect(t.screenBg, const Color(0xFF112233));
    expect(t.sidebarBg, isNull);
    expect(t.sidebarText, const Color(0xFFFFFFFF));
    expect(t.sidebarBold, isTrue);
    expect(t.name!.font, 'Inter');
    expect(t.name!.size, 18);
    expect(t.price, isNull);
    expect(t.description!.font, 'Swiss721Light');
  });

  test('round-trips through JSON and compares by value', () {
    final a = KioskTheme.fromJson({'screen': {'bg': '#112233'}});
    final b = KioskTheme.fromJson(a.toJson());
    expect(a, b);
    expect(a == KioskTheme.none, isFalse);
  });

  test('apply scales size by the card factor and keeps caller colour', () {
    const t = KioskTextTheme(font: 'Swiss721Light', size: 20);
    final s = t.apply(const TextStyle(fontSize: 14), scale: 0.5, color: Colors.red);
    expect(s.fontFamily, 'Swiss721Light');
    expect(s.fontFamilyFallback, ['NunitoSans']);
    expect(s.fontSize, 10);
    expect(s.color, Colors.red);
  });

  test('customize and cart_success survive the round trip and change equality',
      () {
    const json = {
      'screen': {'bg': '#112233'},
      'customize': {
        'steps': {'bg': '#AABBCC', 'text': '#000000'},
        'option': {'bg': '#FFFFFF'},
        'option_name': {'font': 'Inter', 'size': 12.5},
      },
      'cart_success': {
        'total': {'size': 32.0, 'color': '#010203'}
      },
    };
    final t = KioskTheme.fromJson(json);
    expect(t.toJson(), json);
    expect(KioskTheme.fromJson(t.toJson()), t);
    expect(t, isNot(KioskTheme.fromJson({'screen': {'bg': '#112233'}})));
    expect(t.isEmpty, isFalse);
    expect(
        KioskTheme.fromJson({'cart_success': {'total': {'size': 32}}}).isEmpty,
        isFalse);
    // Malformed groups are dropped, never thrown on.
    expect(
        KioskTheme.fromJson({
          'customize': 'x',
          'cart_success': {'title': {'size': 900, 'font': 'Rubik'}, 'screen': 3}
        }).isEmpty,
        isTrue);
  });

  test('added-to-cart logo stays readable on any saved background', () {
    const builtIn = Color(0xFF231F20);
    Color on(String bg) => KioskCartSuccessTheme.fromJson({
          'screen': {'bg': bg}
        }).logoColor(builtIn);

    expect(KioskCartSuccessTheme.none.logoColor(builtIn), builtIn);
    expect(on('#F9F1DF'), builtIn);
    expect(on('#10302B'), Colors.white);
    for (int g = 0; g < 256; g++) {
      final String hex = g.toRadixString(16).padLeft(2, '0');
      final double a = on('#$hex$hex$hex').computeLuminance() + 0.05;
      final double b = Color.fromARGB(255, g, g, g).computeLuminance() + 0.05;
      expect(a > b ? a / b : b / a, greaterThan(4), reason: hex);
    }
  });

  test('landscape-only elements follow the shared ones until set', () {
    KioskCustomizeTheme of(Map<String, dynamic> json) =>
        KioskCustomizeTheme.fromJson(json);
    const shared = {
      'screen': {'bg': '#10302B'},
      'steps': {'bg': '#F2C14E', 'text': '#010203'},
    };
    final t = of(shared);
    expect(t.panelFill, const Color(0xFF10302B));
    expect(t.quantityInk, const Color(0xFFF2C14E));
    expect(t.quantityOnInk, const Color(0xFF010203));
    expect(t.toJson(), shared); // followed, never stored

    final own = of({
      ...shared,
      'panel': {'bg': '#FFFFFF'},
      'quantity': {'bg': '#000000', 'text': '#FFFFFF'},
    });
    expect(own.panelFill, const Color(0xFFFFFFFF));
    expect(own.quantityInk, const Color(0xFF000000));
    expect(own.quantityOnInk, const Color(0xFFFFFFFF));

    expect(KioskCustomizeTheme.none.panelFill, isNull);
    expect(KioskCustomizeTheme.none.quantityInk, isNull);
    expect(KioskCustomizeTheme.none.quantityOnInk, isNull);
  });
}
