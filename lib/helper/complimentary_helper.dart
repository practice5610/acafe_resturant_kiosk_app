import 'package:acafe_customer/common/models/cart_model.dart';
import 'package:acafe_customer/common/models/product_model.dart';

/// Complimentary ("the first N of these options are free"), the same rule as
/// the server's `ComplimentaryAllowance`, for ONE unit of a line.
///
/// Picks are walked in menu order, which is the order the order body posts
/// them in. Every portion of a complimentary pick uses one unit of the group's
/// allowance; a pick that costs nothing (a default, a 0-price option) uses
/// none. Line quantity never enters: callers price one unit and multiply.
class ComplimentaryHelper {
  /// Free portions of each pick, same indexes as [picks].
  static List<int> freeUnits(int freeLimit,
      List<({double price, bool complimentary, int units})> picks) {
    int remaining = freeLimit > 0 ? freeLimit : 0;
    return [
      for (final pick in picks)
        () {
          if (!pick.complimentary || pick.price <= 0 || pick.units <= 0) {
            return 0;
          }
          final int free = pick.units < remaining ? pick.units : remaining;
          remaining -= free;
          return free;
        }(),
    ];
  }

  /// Which of [group]'s options are picked and free, by option index.
  static List<bool> freeOptions(Variation group, List<bool?> picked) {
    final List<VariationValue> values = group.variationValues ?? const [];
    final List<int> free = freeUnits(group.freeLimit, [
      for (int i = 0; i < values.length; i++)
        (
          price: values[i].optionPrice ?? 0,
          complimentary: values[i].isComplimentary,
          units: i < picked.length && picked[i] == true ? 1 : 0,
        ),
    ]);
    return [for (final int units in free) units > 0];
  }

  /// What [group]'s picks add to the unit price.
  static double variationPrice(Variation group, List<bool?> picked) {
    final List<VariationValue> values = group.variationValues ?? const [];
    final List<bool> free = freeOptions(group, picked);
    double total = 0;
    for (int i = 0; i < values.length; i++) {
      if (i < picked.length && picked[i] == true && !free[i]) {
        total += values[i].optionPrice ?? 0;
      }
    }
    return total;
  }

  /// Free portions per add-on id, for one unit's add-ons. Only ids with at
  /// least one free portion are in it.
  static Map<int, int> freeAddOnUnits(Product? product, List<AddOn> picks) {
    final Map<int, int> result = {};
    for (final AddOnGroup group
        in product?.effectiveAddOnGroups ?? const <AddOnGroup>[]) {
      if (group.freeLimit <= 0) continue;
      final Map<int?, AddOns> members = {for (final a in group.addons) a.id: a};
      final List<AddOn> inGroup = [
        for (final pick in picks)
          if (pick.id != null && members.containsKey(pick.id)) pick,
      ];
      final List<int> free = freeUnits(group.freeLimit, [
        for (final pick in inGroup)
          (
            price: members[pick.id]!.effectivePrice,
            complimentary: members[pick.id]!.isComplimentary,
            units: pick.quantity ?? 1,
          ),
      ]);
      for (int i = 0; i < inGroup.length; i++) {
        if (free[i] > 0) {
          result[inGroup[i].id!] = (result[inGroup[i].id!] ?? 0) + free[i];
        }
      }
    }
    return result;
  }

  /// The customize screen's active add-ons, in menu order.
  static List<AddOn> pickedAddOns(
          Product product, List<bool> active, List<int?> quantities) =>
      [
        for (int i = 0; i < (product.addOns?.length ?? 0); i++)
          if (i < active.length && active[i])
            AddOn(
                id: product.addOns![i].id,
                quantity: i < quantities.length ? quantities[i] : 1),
      ];

  /// How many free picks to announce on a group's heading; 0 announces none.
  static int announcedForVariation(Variation group) =>
      (group.variationValues ?? const <VariationValue>[])
              .any((v) => v.isComplimentary && (v.optionPrice ?? 0) > 0)
          ? group.freeLimit
          : 0;

  static int announcedForAddOns(AddOnGroup group) =>
      group.addons.any((a) => a.isComplimentary && a.effectivePrice > 0)
          ? group.freeLimit
          : 0;
}
