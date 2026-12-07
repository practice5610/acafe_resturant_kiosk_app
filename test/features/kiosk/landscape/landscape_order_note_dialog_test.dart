import 'package:acafe_customer/features/cart/domain/reposotories/cart_repo.dart';
import 'package:acafe_customer/features/cart/providers/cart_provider.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_keyboard.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_order_note_dialog.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_popup.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/kiosk_layout_harness.dart';

/// Landscape order note — Figma 2780:4476 ("11 Order note pop-up").
void main() {
  setUpAll(loadKioskTestFonts);

  Future<CartProvider> open(
    WidgetTester tester, {
    Size size = const Size(1366, 1024),
    String note = '',
  }) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final cart = CartProvider(cartRepo: CartRepo(sharedPreferences: prefs))
      ..setOrderNote(note);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    late BuildContext ctx;
    await tester.pumpWidget(ChangeNotifierProvider<CartProvider>.value(
      value: cart,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Builder(builder: (context) {
          ctx = context;
          return const Scaffold(body: SizedBox.expand());
        }),
      ),
    ));
    showLandscapeOrderNoteDialog(ctx);
    await tester.pumpAndSettle();
    return cart;
  }

  String text(WidgetTester tester) =>
      tester.widget<TextField>(find.byType(TextField)).controller!.text;

  final Finder card = find.byType(LandscapePopupCard);
  final Finder save = find.byKey(LandscapeOrderNoteKeys.save);
  final Finder cancel = find.byKey(LandscapeOrderNoteKeys.cancel);

  testWidgets('matches the Figma frame at design scale', (tester) async {
    await open(tester);
    final Rect c = tester.getRect(card);
    expect(c.topLeft, const Offset(363, 28));
    expect(c.width, 640);
    expect(c.height, closeTo(338.2, 0.5));
    final Rect field =
        tester.getRect(find.byKey(LandscapeOrderNoteKeys.field));
    expect(field.topLeft - c.topLeft, const Offset(48, 136));
    expect(field.width, 544);
    expect(tester.getRect(cancel).size, const Size(264, 60));
    expect(tester.getRect(save).left - c.left, 328);
    expect(tester.getRect(find.byType(LandscapeKeyboard)).top,
        closeTo(428.2, 0.5));
  });

  for (final Size size in const [
    Size(1512, 828), // the reported browser window
    Size(1366, 768),
    Size(1280, 800),
    Size(1024, 768),
    Size(900, 600),
    Size(1920, 1080),
    Size(1000, 1000),
    Size(2560, 1080),
  ]) {
    testWidgets('keyboard never covers the card at $size', (tester) async {
      await open(tester, size: size);
      expect(tester.takeException(), isNull);
      final Rect c = tester.getRect(card);
      final Rect board = tester.getRect(find.byType(LandscapeKeyboard));
      expect(c.top, greaterThanOrEqualTo(0));
      expect(c.bottom, lessThanOrEqualTo(board.top));
      expect(board.bottom, closeTo(size.height, 0.5));
      expect(board.width, size.width);
    });
  }

  testWidgets('types on the board, keeps focus, and SAVE NOTE stores it',
      (tester) async {
    final cart = await open(tester);
    // First letter is a capital, then the board drops to lower case.
    await tester.tap(find.text('N'));
    await tester.pump();
    await tester.tap(find.text('o'));
    await tester.tap(find.text('Space'));
    await tester.tap(find.text('2'));
    await tester.tap(find.text('x'));
    await tester.tap(find.byType(SvgPicture).last); // backspace
    await tester.pump();
    expect(text(tester), 'No 2');
    expect(
        tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus,
        isTrue);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(cart.orderNote, 'No 2');
    expect(card, findsNothing);
  });

  testWidgets('SAVE NOTE does nothing while there is no note', (tester) async {
    await open(tester);
    await tester.tap(save, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(card, findsOneWidget);
  });

  testWidgets('a saved note opens in place and can be removed', (tester) async {
    final cart = await open(tester, note: 'No ice');
    expect(text(tester), 'No ice');
    await tester.tap(find.text('Clear'));
    await tester.pump();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(cart.orderNote, '');
  });

  for (final (String name, Future<void> Function(WidgetTester) close) in [
    ('CANCEL', (WidgetTester t) => t.tap(cancel)),
    ('X', (WidgetTester t) => t.tap(find.byKey(LandscapePopupCard.closeKey))),
    ('the scrim', (WidgetTester t) => t.tapAt(const Offset(40, 100))),
  ]) {
    testWidgets('$name closes without changes', (tester) async {
      final cart = await open(tester, note: 'No ice');
      await tester.tap(find.text('Clear'));
      await tester.pump();
      await close(tester);
      await tester.pumpAndSettle();
      expect(card, findsNothing);
      expect(cart.orderNote, 'No ice');
    });
  }

  testWidgets('a tap between keys does not close the pop-up', (tester) async {
    await open(tester);
    await tester.tapAt(const Offset(40, 700));
    await tester.pumpAndSettle();
    expect(card, findsOneWidget);
  });

  testWidgets('a long note scrolls to the caret and stops at 255',
      (tester) async {
    await open(tester, note: 'extra napkins ' * 18); // 251 once trimmed
    for (int i = 0; i < 8; i++) {
      await tester.tap(find.text('z'));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(text(tester).length, 255);
    final ScrollPosition p = tester
        .state<ScrollableState>(find.descendant(
            of: find.byType(TextField), matching: find.byType(Scrollable)))
        .position;
    expect(p.maxScrollExtent, greaterThan(0));
    expect(p.pixels, closeTo(p.maxScrollExtent, 1));
    expect(tester.takeException(), isNull);
  });
}
