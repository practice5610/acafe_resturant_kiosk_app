import 'package:acafe_customer/common/models/product_model.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_translate.dart';
import 'package:acafe_customer/helper/complimentary_helper.dart';
import 'package:acafe_customer/common/providers/product_provider.dart';
import 'package:flutter/widgets.dart';

/// "Free", in place of a covered pick's price.
String complimentaryFreeLabel(BuildContext context) =>
    kioskTranslate(context, 'complimentary_free', 'Free');

/// [text] followed by "· 3 free", or [text] alone for a group without Free.
String withFreeCount(BuildContext context, String text, int count) => count > 0
    ? '$text · ${kioskTranslate(context, 'complimentary_count', '{n} free').replaceAll('{n}', '$count')}'
    : text;

/// Whether option [valueIndex] of variation [index] is picked and covered.
bool isOptionFree(
    ProductProvider picks, int index, Variation group, int valueIndex) {
  if (group.freeLimit <= 0 || index >= picks.selectedVariations.length) {
    return false;
  }
  return ComplimentaryHelper.freeOptions(
      group, picks.selectedVariations[index])[valueIndex];
}

/// Free portions of [addon] among the current picks.
int addOnFreeUnits(ProductProvider picks, Product product, AddOns addon) =>
    ComplimentaryHelper.freeAddOnUnits(
        product,
        ComplimentaryHelper.pickedAddOns(
            product, picks.addOnActiveList, picks.addOnQtyList))[addon.id] ??
    0;

/// Whether every portion of [addon] is covered. A partly covered one keeps
/// showing its normal price.
bool isAddOnFree(
        ProductProvider picks, Product product, AddOns addon, int quantity) {
  final int free = addOnFreeUnits(picks, product, addon);
  return free > 0 && free >= quantity;
}
