import 'package:acafe_customer/data/datasource/remote/dio/dio_client.dart';
import 'package:acafe_customer/data/datasource/remote/dio/logging_interceptor.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_auth_repo.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_manager_repo.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_logout_dialog.dart';
import 'package:acafe_customer/features/kiosk/providers/kiosk_auth_provider.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_logout_button.dart';
import 'package:acafe_customer/features/pos/providers/pos_session_provider.dart';
import 'package:acafe_customer/helper/router_helper.dart';
import 'package:acafe_customer/utill/app_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('LOG OUT signs the device out and opens the login screen',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 1024);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      AppConstants.token: 'device-token',
      AppConstants.branch: 1,
      AppConstants.kioskDeviceCategory: 'kiosk',
    });
    final prefs = await SharedPreferences.getInstance();
    final dio = DioClient('http://localhost', null,
        loggingInterceptor: LoggingInterceptor(), sharedPreferences: prefs);
    final auth = KioskAuthProvider(
        kioskAuthRepo: KioskAuthRepo(dioClient: dio, sharedPreferences: prefs));
    final router = GoRouter(initialLocation: '/menu', routes: [
      GoRoute(
        path: '/menu',
        builder: (context, _) => Scaffold(
          body: TextButton(
            onPressed: () async {
              if (await showLandscapeLogoutDialog(context, s: 1) &&
                  context.mounted) {
                await logoutKioskDevice(context);
              }
            },
            child: const Text('open'),
          ),
        ),
      ),
      GoRoute(
        path: RouterHelper.kioskLoginScreen,
        builder: (_, __) => const Scaffold(body: Text('LOGIN SCREEN')),
      ),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<KioskAuthProvider>.value(value: auth),
        ChangeNotifierProvider<PosSessionProvider>(
            create: (_) => PosSessionProvider(
                kioskManagerRepo: KioskManagerRepo(
                    dioClient: dio, sharedPreferences: prefs))),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(auth.isLoggedIn(), isTrue);

    await tester.tap(find.text('LOG OUT'));
    await tester.pumpAndSettle();
    expect(auth.isLoggedIn(), isFalse);
    expect(find.text('LOGIN SCREEN'), findsOneWidget);
  });
}
