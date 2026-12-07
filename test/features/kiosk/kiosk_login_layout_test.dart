import 'package:acafe_customer/features/kiosk/screens/kiosk_login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../helpers/kiosk_layout_harness.dart';

/// The login screen is one card, sized from the screen and centred on it in
/// both orientations. These tests hold that contract at the viewports the kiosk
/// actually ships on.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<SingleChildWidget> withAuth;
  final Finder card = find.byKey(const ValueKey('kioskLoginCard'));
  final Finder form = find.byKey(const ValueKey('kioskLoginForm'));

  setUpAll(() async {
    await loadKioskTestFonts();
    withAuth = await kioskBaseProviders(withAuth: true);
  });

  Future<void> open(WidgetTester tester, Size size) async {
    await pumpKioskScreen(tester, size, const KioskLoginScreen(),
        providers: withAuth);
    await settleKiosk(tester);
    expectNoOverflow(tester, size);
  }

  Rect buttonRect(WidgetTester tester) => tester.getRect(find
      .ancestor(of: find.text('LOGIN'), matching: find.byType(SizedBox))
      .first);

  for (final size in const [
    Size(375, 812), // narrow browser window
    Size(500, 800), // small desktop browser window
    Size(800, 1280), // portrait tablet kiosk
    Size(1080, 1920), // production kiosk panel
    Size(1024, 600), // short window
    Size(1280, 800), // landscape kiosk
    Size(1920, 1080), // large POS monitor
  ]) {
    testWidgets('$size: the card is centred and fully on screen',
        (tester) async {
      await open(tester, size);
      final Rect rect = tester.getRect(card);
      expect(rect.center.dx, closeTo(size.width / 2, 1));
      expect(rect.center.dy, closeTo(size.height / 2, 1));
      expect(rect.left, greaterThanOrEqualTo(16));
      expect(rect.top, greaterThanOrEqualTo(16));
      expect(buttonRect(tester).height, greaterThanOrEqualTo(48));
    });
  }

  testWidgets('the form grows with the screen', (tester) async {
    await open(tester, const Size(500, 800));
    final double small = tester.getSize(form).width;
    await open(tester, const Size(1080, 1920));
    expect(small, lessThan(380));
    expect(tester.getSize(form).width, greaterThan(540));
  });

  testWidgets('keyboard re-centres the card without resizing it',
      (tester) async {
    const Size size = Size(800, 1280);
    await open(tester, size);
    final Size before = tester.getSize(form);

    // The harness pins its own MediaQuery, so the keyboard is raised there.
    await tester.pumpWidget(MultiProvider(
      providers: withAuth,
      child: const MediaQuery(
        data: MediaQueryData(
          size: size,
          viewInsets: EdgeInsets.only(bottom: 400),
        ),
        child: MaterialApp(home: KioskLoginScreen()),
      ),
    ));
    await settleKiosk(tester);

    expectNoOverflow(tester, size);
    expect(tester.getSize(form), before);
    expect(tester.getRect(card).center.dy, closeTo((size.height - 400) / 2, 1));
    expect(buttonRect(tester).bottom, lessThanOrEqualTo(size.height - 400));
  });

  testWidgets('rotating keeps the typed text and the focused field',
      (tester) async {
    await open(tester, const Size(800, 1280));
    await tester.enterText(find.byType(TextField).first, 'till-1');
    await open(tester, const Size(1280, 800));

    expect(find.text('till-1'), findsOneWidget);
    expect(
        tester
            .widget<TextField>(find.byType(TextField).first)
            .focusNode!
            .hasFocus,
        isTrue);
  });

  testWidgets('empty login shows both errors without overflowing',
      (tester) async {
    const Size size = Size(375, 667);
    await open(tester, size);
    await tester.tap(find.text('LOGIN'));
    await settleKiosk(tester);

    expectNoOverflow(tester, size);
    expect(find.text('Username is required'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);
  });
}
