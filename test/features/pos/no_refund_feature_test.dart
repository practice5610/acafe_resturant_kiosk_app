import 'dart:io';

import 'package:acafe_customer/features/pos/providers/pos_access_scope.dart';
import 'package:flutter_test/flutter_test.dart';

/// The app has no refunds: staff refund by hand in the MagicPay portal, and the
/// backend's refund endpoints are gone (404). These checks keep the feature
/// from creeping back in.
void main() {
  test('no refund endpoint is configured', () {
    final String constants =
        File('lib/utill/app_constants.dart').readAsStringSync();
    expect(constants, isNot(contains('order/refund')));
    expect(constants, isNot(contains('payment/refund')));
  });

  test('the refund screen, session and repo are gone', () {
    for (final String path in [
      'lib/features/pos/screens/pos_refund_screen.dart',
      'lib/features/pos/domain/pos_refund_session.dart',
      'lib/features/pos/domain/pos_refund_repo.dart',
    ]) {
      expect(File(path).existsSync(), isFalse, reason: path);
    }
  });

  test('there is no refund route', () {
    final String routes =
        File('lib/features/pos/domain/pos_routes.dart').readAsStringSync();
    expect(routes.toLowerCase(), isNot(contains('refund')));
    final String router =
        File('lib/features/pos/pos_router.dart').readAsStringSync();
    expect(router.toLowerCase(), isNot(contains('refund')));
  });

  test('there is no refund permission', () {
    final String scope =
        File('lib/features/pos/providers/pos_access_scope.dart')
            .readAsStringSync();
    expect(scope, isNot(contains('process_refunds')));
    // Sanity: the file read is the one that defines the permission keys.
    expect(scope, contains(PosPermission.voidOrders));
  });
}
