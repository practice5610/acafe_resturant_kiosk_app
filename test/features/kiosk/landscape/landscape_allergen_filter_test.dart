import 'package:acafe_customer/features/kiosk/domain/kiosk_allergen.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_allergen_filter.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_popup.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/kiosk_layout_harness.dart';

/// Landscape "Filter by allergen" pop-up (Figma 2780:5413): geometry at
/// design scale, the Hide chips, and that only APPLY reaches the menu filter.
void main() {
  // Real Loew / Swiss 721, so the frame geometry is the device's.
  setUpAll(loadKioskTestFonts);
  setUp(KioskAllergenPreferences.instance.reset);
  tearDown(KioskAllergenPreferences.instance.reset);

  Future<void> open(WidgetTester tester, {void Function(bool)? onResult}) async {
    tester.view.physicalSize = const Size(1366, 1024);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => Align(
            alignment: Alignment.topLeft,
            child: TextButton(
              onPressed: () async {
                final bool r =
                    await showLandscapeAllergenFilter(context, s: 1.0);
                onResult?.call(r);
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Finder row(KioskAllergen a) =>
      find.byKey(LandscapeAllergenFilterCard.rowKey(a));
  Finder chip(KioskAllergen a) =>
      find.byKey(LandscapeAllergenFilterCard.chipKey(a));

  testWidgets('matches the frame at design scale', (tester) async {
    await open(tester);

    final Rect card = tester.getRect(find.byType(LandscapeAllergenFilterCard));
    expect(card.width, 750);
    expect(card.left, 308);
    expect(card.height, closeTo(757.2, 2.5));
    expect(card.center.dy, closeTo(512, 0.01));

    // Rows: 680.7 wide at x 34.65, 69 high, 8.66 apart, in the frame's order.
    final List<Rect> rows = [
      for (final a in KioskAllergen.values) tester.getRect(row(a)),
    ];
    for (final Rect r in rows) {
      expect(r.left - card.left, closeTo(34.649, 0.01));
      expect(r.width, closeTo(680.703, 0.01));
      expect(r.height, 69);
    }
    for (int i = 1; i < rows.length; i++) {
      expect(rows[i].top - rows[i - 1].bottom, closeTo(8.662, 0.01));
    }
    expect(rows.first.top - card.top, closeTo(163.07 + 66.77, 2.5));

    final Rect apply =
        tester.getRect(find.byKey(LandscapeAllergenFilterCard.applyKey));
    expect(apply.height, 60);
    expect(apply.width, closeTo(680.703, 0.01));
    expect(apply.top - rows.last.bottom, closeTo(23.099, 0.01));

    expect(
        tester.getTopLeft(find.byKey(LandscapePopupCard.closeKey)) -
            card.topLeft,
        const Offset(40, 54));
  });

  testWidgets('uses the frame copy', (tester) async {
    await open(tester);

    expect(find.text('Filter by allergen'), findsOneWidget);
    expect(
        find.text(
            'Tick everything you want to avoid. We hide it from the menu.'),
        findsOneWidget);
    for (final String label in ['Egg', 'Gluten', 'Dairy', 'Nuts', 'Soy']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('APPLY FILTERS'), findsOneWidget);
    // This is the only filter: none of the old sheet's sections.
    expect(find.textContaining('Sort'), findsNothing);
    expect(find.textContaining('Price'), findsNothing);
  });

  testWidgets('ticking a row adds its Hide chip; the chip removes it',
      (tester) async {
    await open(tester);
    expect(chip(KioskAllergen.nuts), findsNothing);

    await tester.tap(row(KioskAllergen.nuts));
    await tester.pumpAndSettle();
    expect(chip(KioskAllergen.nuts), findsOneWidget);
    expect(find.text('NUTS'), findsOneWidget);

    await tester.tap(chip(KioskAllergen.nuts));
    await tester.pumpAndSettle();
    expect(chip(KioskAllergen.nuts), findsNothing);
  });

  testWidgets('ticking does not change the card height', (tester) async {
    await open(tester);
    final double before =
        tester.getSize(find.byType(LandscapeAllergenFilterCard)).height;

    for (final a in KioskAllergen.values) {
      await tester.tap(row(a));
    }
    await tester.pumpAndSettle();

    expect(tester.getSize(find.byType(LandscapeAllergenFilterCard)).height,
        before);
    expect(tester.takeException(), isNull);
  });

  testWidgets('APPLY FILTERS commits the selection', (tester) async {
    bool? result;
    await open(tester, onResult: (r) => result = r);

    await tester.tap(row(KioskAllergen.nuts));
    await tester.tap(row(KioskAllergen.milk));
    await tester.pumpAndSettle();
    // Nothing reaches the menu before APPLY.
    expect(KioskAllergenPreferences.instance.avoided, isEmpty);

    await tester.tap(find.byKey(LandscapeAllergenFilterCard.applyKey));
    await tester.pumpAndSettle();

    expect(result, isTrue);
    expect(KioskAllergenPreferences.instance.avoided,
        {KioskAllergen.nuts, KioskAllergen.milk});
    expect(find.byType(LandscapeAllergenFilterCard), findsNothing);
  });

  testWidgets('close and scrim change nothing', (tester) async {
    KioskAllergenPreferences.instance.applySelection({KioskAllergen.egg});

    bool? result;
    await open(tester, onResult: (r) => result = r);
    // Opens on what is already hidden.
    expect(chip(KioskAllergen.egg), findsOneWidget);

    await tester.tap(row(KioskAllergen.soybeans));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(LandscapePopupCard.closeKey));
    await tester.pumpAndSettle();
    expect(result, isFalse);
    expect(KioskAllergenPreferences.instance.avoided, {KioskAllergen.egg});

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(row(KioskAllergen.egg));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(1340, 1000));
    await tester.pumpAndSettle();
    expect(KioskAllergenPreferences.instance.avoided, {KioskAllergen.egg});
    expect(find.byType(LandscapeAllergenFilterCard), findsNothing);
  });

  testWidgets('APPLY with everything unticked clears the filter',
      (tester) async {
    KioskAllergenPreferences.instance.applySelection({KioskAllergen.nuts});
    await open(tester);

    await tester.tap(chip(KioskAllergen.nuts));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(LandscapeAllergenFilterCard.applyKey));
    await tester.pumpAndSettle();

    expect(KioskAllergenPreferences.instance.avoided, isEmpty);
  });
}
