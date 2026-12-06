import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_cancel_dialog.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_popup.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/kiosk_layout_harness.dart';

/// B-04 "Cancel your order?" on the shared landscape pop-up shell: geometry
/// at design scale, every way of closing it, and the open/close motion.
void main() {
  // Real Loew / Swiss 721: with the test fallback font the subtitle wraps and
  // the frame geometry below would not be the device's.
  setUpAll(loadKioskTestFonts);

  Future<void> open(
    WidgetTester tester, {
    void Function(bool)? onResult,
    int? itemCount = 3,
  }) async {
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
                final bool r = await showLandscapeCancelOrderDialog(context,
                    s: 1.0, itemCount: itemCount);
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

  testWidgets('matches the B-04 frame at design scale', (tester) async {
    await open(tester);

    final Rect card = tester.getRect(find.byType(LandscapePopupCard));
    expect(card, const Rect.fromLTWH(363, 389, 640, 246));

    final Rect yes = tester.getRect(find
        .ancestor(
            of: find.text('YES, CANCEL'), matching: find.byType(Container))
        .first);
    final Rect keep = tester.getRect(find
        .ancestor(
            of: find.text('KEEP ORDERING'), matching: find.byType(Container))
        .first);
    expect(yes.topLeft - card.topLeft, const Offset(48, 146));
    expect(yes.size, const Size(264, 60));
    expect(keep.size, yes.size);
    expect(keep.left - yes.right, 16);
    expect(keep.right - card.left, 48 + 544);

    expect(
        tester.getTopLeft(find.byKey(LandscapePopupCard.closeKey)) -
            card.topLeft,
        const Offset(40, 30));
  });

  testWidgets('the subtitle carries the real item count', (tester) async {
    await open(tester, itemCount: 7);
    expect(
        find.text(
            'All 7 items will be removed and you go back to the start screen.'),
        findsOneWidget);
  });

  testWidgets('a single item reads as singular', (tester) async {
    await open(tester, itemCount: 1);
    expect(
        find.text(
            'Your item will be removed and you go back to the start screen.'),
        findsOneWidget);
  });

  testWidgets('the close button resolves false', (tester) async {
    bool? result;
    await open(tester, onResult: (r) => result = r);

    await tester.tap(find.byKey(LandscapePopupCard.closeKey));
    await tester.pumpAndSettle();

    expect(result, isFalse);
    expect(find.text('Cancel your order?'), findsNothing);
  });

  testWidgets('tapping the scrim resolves false', (tester) async {
    bool? result;
    await open(tester, onResult: (r) => result = r);

    await tester.tapAt(const Offset(1300, 980));
    await tester.pumpAndSettle();

    expect(result, isFalse);
    expect(find.text('Cancel your order?'), findsNothing);
  });

  testWidgets('back closes it like the close button', (tester) async {
    bool? result;
    await open(tester, onResult: (r) => result = r);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(result, isFalse);
  });

  testWidgets('a tap inside the card does not close it', (tester) async {
    bool? result;
    await open(tester, onResult: (r) => result = r);

    await tester.tap(find.text('Cancel your order?'));
    await tester.pumpAndSettle();

    expect(result, isNull);
    expect(find.text('Cancel your order?'), findsOneWidget);
  });

  testWidgets('keyboard focus stays inside the pop-up', (tester) async {
    bool? result;
    await open(tester, onResult: (r) => result = r);

    // Tab round more stops than the pop-up has: focus must never land on the
    // "open" button underneath, so Enter always activates a pop-up control.
    for (int i = 0; i < 7; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final BuildContext? focused = primaryFocus?.context;
      expect(focused, isNotNull);
      expect(
        find.descendant(
          of: find.byType(LandscapePopupCard),
          matching: find.byWidget(focused!.widget),
        ),
        findsOneWidget,
        reason: 'focus escaped the pop-up on tab ${i + 1}',
      );
    }
    expect(result, isNull);
  });

  testWidgets('the card scales up from 0.94 while the scrim fades in',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 1024);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showLandscapeCancelOrderDialog(context, s: 1.0),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pump(); // route pushed, animation at 0
    await tester.pump(const Duration(milliseconds: 60));

    // Mid-animation the card is painted smaller and lower than at rest.
    final Rect early = tester.getRect(find.byType(LandscapePopupCard));
    expect(early.width, lessThan(640));
    expect(early.width, greaterThanOrEqualTo(640 * 0.94));
    expect(early.center.dy, greaterThan(512));

    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byType(LandscapePopupCard)),
        const Offset(363, 389));
  });
}
