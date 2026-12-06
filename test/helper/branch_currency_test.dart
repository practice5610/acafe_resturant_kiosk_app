import 'package:acafe_customer/common/models/api_response_model.dart';
import 'package:acafe_customer/data/datasource/remote/dio/dio_client.dart';
import 'package:acafe_customer/data/datasource/remote/dio/logging_interceptor.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_auth_repo.dart';
import 'package:acafe_customer/features/kiosk/providers/kiosk_auth_provider.dart';
import 'package:acafe_customer/helper/branch_currency.dart';
import 'package:acafe_customer/helper/price_converter_helper.dart';
import 'package:acafe_customer/utill/app_constants.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A repo whose /device/me answers with [meBody].
class _Repo extends KioskAuthRepo {
  Map<String, dynamic> meBody = const {};
  _Repo({required super.dioClient, required super.sharedPreferences});

  @override
  Future<ApiResponseModel> getMe() async => ApiResponseModel.withSuccess(
        Response(
          requestOptions: RequestOptions(path: AppConstants.kioskDeviceMeUri),
          statusCode: 200,
          data: meBody,
        ),
      );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  late _Repo repo;
  late KioskAuthProvider auth;

  setUp(() async {
    BranchCurrency.debugReset();
    SharedPreferences.setMockInitialValues({
      AppConstants.token: 'tok',
      AppConstants.branch: 1,
      AppConstants.kioskDeviceId: 1,
    });
    prefs = await SharedPreferences.getInstance();
    repo = _Repo(
      dioClient: DioClient('http://127.0.0.1:1', null,
          loggingInterceptor: LoggingInterceptor(), sharedPreferences: prefs),
      sharedPreferences: prefs,
    );
    auth = KioskAuthProvider(kioskAuthRepo: repo);
  });

  test('device/me branch currency is stored and prices use its symbol',
      () async {
    repo.meBody = {
      'device': {'id': 1, 'status': 'active'},
      'branch': {'id': 1, 'currency': 'usd', 'currency_symbol': r'$'},
    };
    expect(await auth.validateSession(), isTrue);

    expect(BranchCurrency.code, 'USD');
    expect(BranchCurrency.symbol, r'$');
    expect(prefs.getString(AppConstants.kioskBranchCurrency), 'USD');
    // No BuildContext in a unit test: the config is absent, so without the
    // branch currency this would read the old '€' fallback.
    expect(PriceConverterHelper.convertPrice(12.5), r'$12.50');
    expect(PriceConverterHelper.currencySymbol(), r'$');
  });

  test('a restart reads the stored currency before the next device/me', () {
    SharedPreferences.setMockInitialValues({});
    prefs.setString(AppConstants.kioskBranchCurrency, 'GBP');
    prefs.setString(AppConstants.kioskBranchCurrencySymbol, '£');
    BranchCurrency.debugReset();
    BranchCurrency.attach(prefs);
    expect(PriceConverterHelper.convertPrice(3), '£3.00');
  });

  test('an older server (no currency) keeps the config fallback', () async {
    repo.meBody = {
      'device': {'id': 1, 'status': 'active'},
      'branch': {'id': 1},
    };
    await auth.validateSession();
    expect(BranchCurrency.symbol, isNull);
    expect(PriceConverterHelper.convertPrice(1), '€1.00');
  });

  test('refreshDeviceSettings stores a changed currency', () async {
    await BranchCurrency.update(code: 'EUR', symbol: '€');
    repo.meBody = {
      'device': {'id': 1, 'status': 'active'},
      'branch': {'id': 1, 'currency': 'USD', 'currency_symbol': r'$'},
    };
    await auth.refreshDeviceSettings();
    expect(BranchCurrency.code, 'USD');
    expect(PriceConverterHelper.convertPrice(2), r'$2.00');
  });

  test('logout forgets it', () async {
    await BranchCurrency.update(code: 'USD', symbol: r'$');
    await auth.logout();
    expect(BranchCurrency.code, isNull);
    expect(prefs.getString(AppConstants.kioskBranchCurrency), isNull);
  });

  group('differsFrom (quote currency vs the screen)', () {
    test('same code is no change; another code is', () async {
      await BranchCurrency.update(code: 'USD', symbol: r'$');
      expect(BranchCurrency.differsFrom('usd'), isFalse);
      expect(BranchCurrency.differsFrom('EUR'), isTrue);
    });

    test('unknown quote currency is not a change', () async {
      await BranchCurrency.update(code: 'USD', symbol: r'$');
      expect(BranchCurrency.differsFrom(null), isFalse);
      expect(BranchCurrency.differsFrom(''), isFalse);
    });

    test('no stored code: compares the symbol the customer sees', () {
      expect(BranchCurrency.differsFrom('USD', shownSymbol: r'$'), isFalse);
      expect(BranchCurrency.differsFrom('USD', shownSymbol: '€'), isTrue);
    });

    test('a code without a symbol gets the usual one', () async {
      await BranchCurrency.update(code: 'GBP');
      expect(BranchCurrency.symbol, '£');
    });
  });
}
