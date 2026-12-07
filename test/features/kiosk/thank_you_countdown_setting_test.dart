@TestOn('vm')
library;

import 'dart:io';

import 'package:acafe_customer/data/datasource/remote/dio/dio_client.dart';
import 'package:acafe_customer/data/datasource/remote/dio/logging_interceptor.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_auth_repo.dart';
import 'package:acafe_customer/features/kiosk/landscape/screens/landscape_order_success_screen.dart';
import 'package:acafe_customer/features/kiosk/providers/kiosk_auth_provider.dart';
import 'package:acafe_customer/features/kiosk/screens/kiosk_order_success_screen.dart';
import 'package:acafe_customer/features/realtime/device_settings_event.dart';
import 'package:acafe_customer/utill/app_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<KioskAuthProvider> _provider() async {
  SharedPreferences.setMockInitialValues({
    AppConstants.token: 'tok',
    AppConstants.branch: 7,
    AppConstants.kioskDeviceId: 42,
  });
  final sp = await SharedPreferences.getInstance();
  final dio = DioClient('http://localhost', null,
      loggingInterceptor: LoggingInterceptor(), sharedPreferences: sp);
  return KioskAuthProvider(
      kioskAuthRepo: KioskAuthRepo(dioClient: dio, sharedPreferences: sp));
}

Future<void> _push(KioskAuthProvider auth, Map<String, dynamic> fields) async {
  final e = DeviceSettingsEvent.fromJson(
      {'device_id': 42, 'branch_id': 7, ...fields});
  await auth.applyDeviceSettingsFromRealtime(
    deviceId: e.deviceId,
    branchId: e.branchId,
    thankYouSeconds: e.thankYouSeconds,
    thankYouTimerText: e.thankYouTimerText,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final fonts = {
      'Loew': ['Loew-Bold.ttf', 'Loew-ExtraBold.ttf'],
      'Swiss721Light': ['Swiss 721 Light.otf'],
    };
    for (final f in fonts.entries) {
      final loader = FontLoader(f.key);
      for (final file in f.value) {
        loader.addFont(File('assets/fonts/$file')
            .readAsBytes()
            .then((b) => b.buffer.asByteData()));
      }
      await loader.load();
    }
  });

  test('ten seconds and the standard text until admin sets them', () async {
    final auth = await _provider();
    expect(auth.thankYouSeconds, 10);
    expect(auth.thankYouTimerText, '');
  });

  test('a live push applies, an older server leaves it, empty text resets',
      () async {
    final auth = await _provider();
    await _push(auth,
        {'thank_you_seconds': 25, 'thank_you_timer_text': 'Bye in'});
    expect(auth.thankYouSeconds, 25);
    expect(auth.thankYouTimerText, 'Bye in');

    await _push(auth, {});
    expect(auth.thankYouSeconds, 25);
    expect(auth.thankYouTimerText, 'Bye in');

    await _push(auth, {'thank_you_seconds': 0, 'thank_you_timer_text': null});
    expect(auth.thankYouSeconds, 25, reason: 'an unusable value is ignored');
    expect(auth.thankYouTimerText, '');
  });

  // The longest text and number admin can save, in wide letters.
  final String longest = 'W' * 30;

  for (final size in const [Size(1080, 1920), Size(494, 800)]) {
    testWidgets('portrait fits the longest text at $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: KioskOrderSuccessScreen(
          orderNumber: '1',
          customerName: 'Dylan',
          receiptUrl: 'https://example.com',
          closesInLabel: longest,
          countdownSeconds: 300,
        ),
      ));
      await tester.pump();
      await tester.tap(find.byType(KioskOrderSuccessScreen));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
      expect(tester.takeException(), isNull);
      expect(find.text(longest), findsOneWidget);
      expect(find.text('300'), findsOneWidget);
    });
  }

  for (final size in const [Size(1366, 1024), Size(1280, 720)]) {
    testWidgets('landscape fits the longest text at $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: LandscapeOrderSuccessScreen(
          orderNumber: '1',
          customerName: 'Dylan',
          receiptUrl: 'https://example.com',
          timerText: longest,
          countdownSeconds: 300,
        ),
      ));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text(longest), findsOneWidget);
      expect(find.text('300'), findsOneWidget);
    });
  }
}
