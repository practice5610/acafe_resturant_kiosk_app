import 'package:acafe_customer/common/models/product_model.dart';
import 'package:acafe_customer/common/providers/product_provider.dart';
import 'package:acafe_customer/common/reposotories/product_repo.dart';
import 'package:acafe_customer/data/datasource/remote/dio/dio_client.dart';
import 'package:acafe_customer/data/datasource/remote/dio/logging_interceptor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Add-on "Max qty": the + stops at the limit; no limit means nothing changes.
void main() {
  Future<ProductProvider> providerFor(List<AddOns> addOns) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final dio = DioClient('http://localhost', null,
        loggingInterceptor: LoggingInterceptor(), sharedPreferences: prefs);
    final product = Product(id: 1, name: 'Latte', addOns: addOns);
    return ProductProvider(
        productRepo: ProductRepo(dioClient: dio, sharedPreferences: prefs))
      ..initData(product, null);
  }

  test('max_quantity is read from the API; absent, zero or junk means no limit', () {
    expect(AddOns.fromJson({'id': 1, 'max_quantity': 3}).maxQuantity, 3);
    expect(AddOns.fromJson({'id': 1, 'max_quantity': '4'}).maxQuantity, 4);
    expect(AddOns.fromJson({'id': 1}).maxQuantity, isNull);
    expect(AddOns.fromJson({'id': 1, 'max_quantity': null}).maxQuantity, isNull);
    expect(AddOns.fromJson({'id': 1, 'max_quantity': 0}).maxQuantity, isNull);
    expect(AddOns.fromJson({'id': 1, 'max_quantity': 'x'}).maxQuantity, isNull);
  });

  test('the + stops at the limit and the - still works', () async {
    final p = await providerFor([AddOns(id: 1, name: 'Oat', maxQuantity: 2)]);
    expect(p.canAddMoreOfAddOn(0), isTrue);
    p.setAddOnQuantity(true, 0);
    expect(p.addOnQtyList[0], 2);
    expect(p.canAddMoreOfAddOn(0), isFalse);
    p.setAddOnQuantity(true, 0);
    p.setAddOnQuantity(true, 0);
    expect(p.addOnQtyList[0], 2, reason: 'stays at the limit');
    p.setAddOnQuantity(false, 0);
    expect(p.addOnQtyList[0], 1);
    expect(p.canAddMoreOfAddOn(0), isTrue);
  });

  test('an add-on without a limit is unchanged', () async {
    final p = await providerFor([AddOns(id: 1, name: 'Free pour')]);
    for (var i = 0; i < 30; i++) {
      p.setAddOnQuantity(true, 0);
    }
    expect(p.addOnQtyList[0], 31);
    expect(p.canAddMoreOfAddOn(0), isTrue);
  });

  test('limits are per add-on', () async {
    final p = await providerFor([
      AddOns(id: 1, name: 'Oat', maxQuantity: 1),
      AddOns(id: 2, name: 'Shot', maxQuantity: 3),
    ]);
    p.setAddOnQuantity(true, 0);
    p.setAddOnQuantity(true, 1);
    p.setAddOnQuantity(true, 1);
    p.setAddOnQuantity(true, 1);
    expect(p.addOnQtyList, [1, 3]);
  });
}
