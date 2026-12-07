import 'package:acafe_customer/features/kiosk/screens/kiosk_login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../helpers/kiosk_layout_harness.dart';

/// The login screen is a photo plus a form sized from the screen: side by side
/// in landscape, photo above form in portrait. These tests hold that contract
/// at the viewports the kiosk actually ships on.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<SingleChildWidget> withAuth;
  final Finder photo = find.byKey(const ValueKey('kioskLoginPhoto'));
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

  void expectFormOnScreen(WidgetTester tester, Size size) {
    final Rect rect = tester.getRect(form);
    expect(rect.top, greaterThanOrEqualTo(0));
    expect(rect.left, greaterThanOrEqualTo(16));
    expect(rect.right, lessThanOrEqualTo(size.width - 16));
    expect(rect.bottom, lessThanOrEqualTo(size.height));
    expect(buttonRect(tester).height, greaterThanOrEqualTo(48));
  }

  for (final size in const [
    Size(375, 812), // narrow browser window
    Size(500, 800), // small desktop browser window
    Size(800, 1280), // portrait tablet kiosk
    Size(1080, 1920), // production kiosk panel
  ]) {
    testWidgets('portrait $size: photo fills the space above the form',
        (tester) async {
      await open(tester, size);
      final Rect photoRect = tester.getRect(photo);
      expect(photoRect.topLeft, Offset.zero);
      expect(photoRect.width, size.width);
      expect(photoRect.height, greaterThan(size.height * 0.3));
      expect(tester.getRect(form).top, greaterThan(photoRect.bottom));
      expect(tester.getRect(form).center.dx, closeTo(size.width / 2, 1));
      expectFormOnScreen(tester, size);
    });
  }

  for (final size in const [
    Size(1024, 600), // short window
    Size(1280, 800), // landscape kiosk
    Size(1920, 1080), // large POS monitor
  ]) {
    testWidgets('landscape $size: photo is the left half, form centred right',
        (tester) async {
      await open(tester, size);
      expect(tester.getRect(photo),
          Rect.fromLTWH(0, 0, size.width / 2, size.height));
      final Rect formRect = tester.getRect(form);
      expect(formRect.center.dx, closeTo(size.width * 0.75, 1));
      expect(formRect.center.dy, closeTo(size.height / 2, 1));
      expectFormOnScreen(tester, size);
    });
  }

  testWidgets('the form grows with the screen', (tester) async {
    await open(tester, const Size(500, 800));
    final double small = tester.getSize(form).width;
    await open(tester, const Size(1080, 1920));
    expect(small, lessThan(380));
    expect(tester.getSize(form).width, greaterThan(540));
  });

  testWidgets('keyboard shrinks the photo, not the form', (tester) async {
    const Size size = Size(800, 1280);
    await open(tester, size);
    final Size before = tester.getSize(form);
    final double photoBefore = tester.getSize(photo).height;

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
    expect(tester.getSize(photo).height, closeTo(photoBefore - 400, 1));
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
