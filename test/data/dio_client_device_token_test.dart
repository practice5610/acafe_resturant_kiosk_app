import 'package:acafe_customer/data/datasource/remote/dio/dio_client.dart';
import 'package:acafe_customer/data/datasource/remote/dio/logging_interceptor.dart';
import 'package:acafe_customer/utill/app_constants.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The no-login POS endpoints (order/place, standalone-payment, invoice,
/// receipt/send) need the device's own token in `X-Device-Token`, so the
/// DioClient sends it on every request once a device session exists.
void main() {
  Future<DioClient> clientWith(Map<String, Object> prefs) async {
    SharedPreferences.setMockInitialValues(prefs);
    final SharedPreferences sp = await SharedPreferences.getInstance();
    return DioClient('http://127.0.0.1:1', null,
        loggingInterceptor: LoggingInterceptor(), sharedPreferences: sp);
  }

  test('a stored device token rides as X-Device-Token on every request',
      () async {
    final DioClient client = await clientWith({AppConstants.token: 'dev-tok'});
    await Future<void>.delayed(Duration.zero);
    expect(client.dio!.options.headers['X-Device-Token'], 'dev-tok');
    expect(client.dio!.options.headers['Authorization'], 'Bearer dev-tok');
  });

  test('no session → no X-Device-Token', () async {
    final DioClient client = await clientWith({});
    await Future<void>.delayed(Duration.zero);
    expect(client.dio!.options.headers.containsKey('X-Device-Token'), isFalse);
  });

  test('a new login updates it; logout removes it', () async {
    final DioClient client = await clientWith({});
    await client.updateHeader(getToken: 'new-tok');
    expect(client.dio!.options.headers['X-Device-Token'], 'new-tok');
    await client.updateHeader(getToken: null);
    expect(client.dio!.options.headers.containsKey('X-Device-Token'), isFalse);
  });

  test('the literal "null" is not a token', () {
    expect(DioClient.deviceTokenHeader('null'), isNull);
    expect(DioClient.deviceTokenHeader(''), isNull);
    expect(DioClient.deviceTokenHeader(' t '), 't');
  });
}
