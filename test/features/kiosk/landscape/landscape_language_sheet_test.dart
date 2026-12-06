import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_language_sheet.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_popup.dart';
import 'package:acafe_customer/utill/app_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/kiosk_layout_harness.dart';

/// Renders the card directly. The full [showLandscapeLanguageSheet] flow needs
/// LocalizationProvider + CategoryProvider (and a network prefetch), so these
/// cover what the B-00a frame actually specifies: which row is highlighted,
/// which are dimmed, and that a tap reports the right language.
void main() {
  // Real Loew / Swiss 721: with the test fallback font the subtitle wraps and
  // the frame geometry below would not be the device's.
  setUpAll(loadKioskTestFonts);

  Widget harness({
    required String current,
    required void Function(String code) onSelect,
    bool saving = false,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: LandscapeLanguageCard(
            s: 1,
            current: current,
            saving: saving,
            onSelect: (l) => onSelect(l.languageCode!),
          ),
        ),
      ),
    );
  }

  testWidgets('lists every kiosk language', (tester) async {
    await tester.pumpWidget(harness(current: 'en', onSelect: (_) {}));

    for (final language in AppConstants.languages) {
      expect(find.text(language.languageName!), findsOneWidget);
    }
  });

  testWidgets('falls back to readable text, never a raw key', (tester) async {
    await tester.pumpWidget(harness(current: 'en', onSelect: (_) {}));

    expect(find.text('Select language'), findsOneWidget);
    expect(find.text('select_language'), findsNothing);
    expect(find.text('Choose the language for the menu and checkout.'),
        findsOneWidget);
    expect(find.text('landscape_language_subtitle'), findsNothing);
  });

  testWidgets('highlights the current language and dims the rest',
      (tester) async {
    await tester.pumpWidget(harness(current: 'nl', onSelect: (_) {}));

    Border borderOf(String code) {
      final Container row = tester.widget<Container>(find
          .descendant(
            of: find.byKey(LandscapeLanguageCard.rowKey(code)),
            matching: find.byType(Container),
          )
          .first);
      return (row.decoration! as BoxDecoration).border! as Border;
    }

    // Selected: 2px ink. Everything else: 1px soft border.
    expect(borderOf('nl').top.width, 2);
    expect(borderOf('nl').top.color, const Color(0xFF0D0D0D));
    for (final language in AppConstants.languages) {
      if (language.languageCode == 'nl') continue;
      expect(borderOf(language.languageCode!).top.width, 1);
      expect(borderOf(language.languageCode!).top.color,
          const Color(0xFFDED8C6));
    }

    final opacities =
        tester.widgetList<Opacity>(find.byType(Opacity)).map((o) => o.opacity);
    expect(opacities.where((o) => o == 1.0), hasLength(1));
    expect(opacities.where((o) => o == 0.85),
        hasLength(AppConstants.languages.length - 1));
  });

  testWidgets('the highlight follows the current language, not a fixed one',
      (tester) async {
    await tester.pumpWidget(harness(current: 'en', onSelect: (_) {}));

    final Opacity english = tester.widget<Opacity>(find.ancestor(
      of: find.text('English'),
      matching: find.byType(Opacity),
    ));
    final Opacity dutch = tester.widget<Opacity>(find.ancestor(
      of: find.text('Nederlands'),
      matching: find.byType(Opacity),
    ));
    expect(english.opacity, 1.0);
    expect(dutch.opacity, 0.85);
  });

  testWidgets('matches the B-00a frame: 640 x 590 with six rows',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 1024);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    const six = ['nl', 'en', 'de', 'fr', 'zh', 'es'];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: LandscapeLanguageCard(
            current: 'nl',
            onSelect: (_) {},
            languages: [
              for (final code in six)
                AppConstants.languages
                    .firstWhere((l) => l.languageCode == code),
            ],
          ),
        ),
      ),
    ));

    final Rect card = tester.getRect(find.byType(LandscapeLanguageCard));
    expect(card.size, const Size(640, 590));
    expect(card.left, 363);
    expect(card.top, 217);

    // Rows: x 48, y 142, 544 x 60, gap 8 — in the frame's order.
    for (int i = 0; i < six.length; i++) {
      final Rect row =
          tester.getRect(find.byKey(LandscapeLanguageCard.rowKey(six[i])));
      expect(row.left - card.left, 48);
      expect(row.top - card.top, 142 + i * 68);
      expect(row.size, const Size(544, 60));
    }

    // Close button: 51 circle at (40, 30).
    final Offset close =
        tester.getTopLeft(find.byKey(LandscapePopupCard.closeKey));
    expect(close - card.topLeft, const Offset(40, 30));
  });

  testWidgets('the card grows with the number of offered languages',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 1024);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: LandscapeLanguageCard(current: 'en', onSelect: (_) {}),
        ),
      ),
    ));

    final int n = AppConstants.languages.length;
    expect(tester.getSize(find.byType(LandscapeLanguageCard)).height,
        142 + n * 60 + (n - 1) * 8 + 48);
  });

  testWidgets('the close button reports close and selects nothing',
      (tester) async {
    final List<String> picked = [];
    int closed = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: LandscapeLanguageCard(
            current: 'en',
            onSelect: (l) => picked.add(l.languageCode!),
            onClose: () => closed++,
          ),
        ),
      ),
    ));

    await tester.tap(find.byKey(LandscapePopupCard.closeKey));
    await tester.pump();

    expect(closed, 1);
    expect(picked, isEmpty);
  });

  testWidgets('tapping a row reports that language', (tester) async {
    final List<String> picked = [];
    await tester.pumpWidget(harness(current: 'en', onSelect: picked.add));

    await tester.tap(find.text('Français'));
    await tester.pump();

    expect(picked, ['fr']);
  });

  testWidgets('rows are inert while a selection is being applied',
      (tester) async {
    final List<String> picked = [];
    await tester.pumpWidget(
        harness(current: 'en', onSelect: picked.add, saving: true));

    await tester.tap(find.text('Deutsch'));
    await tester.pump();

    expect(picked, isEmpty,
        reason: 'a second tap mid-save would race two locales into the cache');
  });
}
