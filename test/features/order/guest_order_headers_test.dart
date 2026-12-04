import 'package:acafe_customer/data/datasource/remote/dio/logging_interceptor.dart';
import 'package:acafe_customer/features/order/domain/reposotories/order_repo.dart';
import 'package:flutter_test/flutter_test.dart';

// order/place rides as a guest (`Bearer null`), so a POS counter sale proves
// which till it came from with the device's own token in X-Device-Token.
// Without it the backend refuses the sale (pos-device-required).
void main() {
  group('guestOrderHeaders', () {
    test('keeps the guest bearer and adds the device token', () {
      expect(guestOrderHeaders('abc.def.ghi'), {
        'Authorization': 'Bearer null',
        'X-Device-Token': 'abc.def.ghi',
      });
    });

    test('sends no device token when the device is not signed in', () {
      for (final token in [null, '', 'null']) {
        expect(guestOrderHeaders(token), {'Authorization': 'Bearer null'});
      }
    });
  });

  test('the request log never prints the device token', () {
    final logged = LoggingInterceptor.sanitizeHeaders({
      'Authorization': 'Bearer null',
      'X-Device-Token': 'eyJ0eXAiOiJKV1QiLCJhbGciOiJSUzI1NiJ9.secret.part',
    });
    expect(logged['X-Device-Token'], '***');
  });
}
