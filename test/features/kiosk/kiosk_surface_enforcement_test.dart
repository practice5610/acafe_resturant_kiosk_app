@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:acafe_customer/common/models/response_model.dart';
import 'package:acafe_customer/data/datasource/remote/dio/dio_client.dart';
import 'package:acafe_customer/data/datasource/remote/dio/logging_interceptor.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_auth_repo.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_login_surface.dart';
import 'package:acafe_customer/features/kiosk/providers/kiosk_auth_provider.dart';
import 'package:acafe_customer/utill/app_constants.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// kiosk.* only runs kiosks and pos.* only runs POS tills: at sign-in, for a
/// session already stored in the browser, and when admin changes the type.
void main() {
  late HttpServer server;
  late String serverCategory;
  late List<String> revoked;

  setUp(() async {
    revoked = <String>[];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((HttpRequest request) async {
      await request.drain<void>();
      if (request.uri.path == AppConstants.kioskDeviceLogoutUri) {
        revoked.add(request.headers.value('authorization') ?? '');
      }
      request.response
        ..statusCode = 200
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({
          'token': 'new-token',
          'branch': {'id': 1, 'name': 'Amsterdam'},
          'device': {
            'id': 7,
            'name': 'Till',
            'category': serverCategory,
            'status': 'active',
          },
        }));
      await request.response.close();
    });
  });

  tearDown(() => server.close(force: true));

  Future<KioskAuthProvider> authOn(
    KioskLoginSurface surface, {
    String? storedCategory,
  }) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      if (storedCategory != null) ...{
        AppConstants.token: 'stored-token',
        AppConstants.branch: 1,
        AppConstants.kioskDeviceId: 7,
        AppConstants.kioskDeviceCategory: storedCategory,
      },
    });
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return KioskAuthProvider(
      surface: surface,
      kioskAuthRepo: KioskAuthRepo(
        dioClient: DioClient(
          'http://127.0.0.1:${server.port}',
          null,
          loggingInterceptor: LoggingInterceptor(),
          sharedPreferences: prefs,
        ),
        sharedPreferences: prefs,
      ),
    );
  }

  const List<(KioskLoginSurface, String, bool)> cases = [
    (KioskLoginSurface.kiosk, 'kiosk', true),
    (KioskLoginSurface.kiosk, 'pos', false),
    (KioskLoginSurface.pos, 'pos', true),
    (KioskLoginSurface.pos, 'kiosk', false),
    (KioskLoginSurface.device, 'kiosk', true),
    (KioskLoginSurface.device, 'pos', true),
  ];

  for (final (surface, category, allowed) in cases) {
    final String verb = allowed ? 'accepts' : 'refuses';

    test('${surface.name} address $verb a $category login', () async {
      serverCategory = category;
      final auth = await authOn(surface);

      final ResponseModel result = await auth.login('till', 'secret1');
      await pumpEventQueue(times: 200);

      expect(result.isSuccess, allowed);
      expect(auth.isLoggedIn(), allowed);
      expect(auth.isLoading, isFalse);
      expect(auth.loginError, allowed ? isEmpty : surface.refusal);
      if (allowed) expect(revoked, isEmpty);
    });

    test('${surface.name} address $verb a stored $category session', () async {
      serverCategory = category;
      final auth = await authOn(surface, storedCategory: category);

      await auth.enforceSurface();

      expect(auth.isLoggedIn(), allowed);
      expect(auth.loginError, allowed ? isEmpty : surface.refusal);
      if (!allowed) expect(auth.isPosDevice, isFalse);
    });

    test('${surface.name} address $verb a live change to $category', () async {
      serverCategory = category;
      final auth = await authOn(surface,
          storedCategory: category == 'pos' ? 'kiosk' : 'pos');

      final outcome = await auth.refreshDeviceSettings();

      expect(
          outcome,
          allowed
              ? KioskDeviceSettingsOutcome.applied
              : KioskDeviceSettingsOutcome.signedOut);
      expect(auth.isLoggedIn(), allowed);
    });

    test('${surface.name} address $verb $category on boot validation',
        () async {
      serverCategory = category;
      final auth = await authOn(surface, storedCategory: category);
      expect(await auth.validateSession(), allowed);
      expect(auth.isLoggedIn(), allowed);
    });
  }

  test('a refused login revokes the token it was given', () async {
    serverCategory = 'pos';
    final auth = await authOn(KioskLoginSurface.kiosk);
    await auth.login('till', 'secret1');
    for (int i = 0; i < 100 && revoked.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(revoked, ['Bearer new-token']);
  });

  test('a till switched to kiosk mode stays signed in on the POS address',
      () async {
    serverCategory = 'pos';
    final auth = await authOn(KioskLoginSurface.pos, storedCategory: 'pos');
    await auth.applyKioskMode(true);
    addTearDown(() => auth.applyKioskMode(false));
    await auth.enforceSurface();
    await auth.refreshDeviceSettings();
    expect(auth.isLoggedIn(), isTrue);
    expect(auth.kioskModeActive, isTrue);
  });

  test('boot without a session shows no error', () async {
    serverCategory = 'pos';
    final auth = await authOn(KioskLoginSurface.pos);
    await auth.enforceSurface();
    expect(auth.loginError, isEmpty);
  });
}
