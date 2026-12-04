import 'package:acafe_customer/common/models/product_model.dart';
import 'package:acafe_customer/common/providers/product_provider.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_customize_analytics.dart';
import 'package:acafe_customer/features/kiosk/providers/kiosk_auth_provider.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

/// Removes an active add-on from a "Your choices" popup (landscape and
/// portrait): records `addon_deselected` and goes through
/// [ProductProvider.toggleAddOnInGroup], so the owning group's rules hold. The
/// group/default index lists are re-derived here because a popup row has no
/// [AddOnGroup] build loop around it.
void kioskRemoveAddOn(
  BuildContext context,
  Product product,
  ProductProvider pp,
  AddOns addon,
  int index,
) {
  AddOnGroup? owner;
  for (final AddOnGroup g in product.effectiveAddOnGroups) {
    if (g.addons.any((a) => a.id == addon.id)) {
      owner = g;
      break;
    }
  }
  final List<int> groupIndexes = owner == null
      ? [index]
      : [
          for (final a in owner.addons)
            if (product.indexOfAddOn(a.id) != null) product.indexOfAddOn(a.id)!,
        ];
  final List<int> defaultIndexes = owner == null
      ? const <int>[]
      : [
          for (final a in owner.addons)
            if (a.isDefault && product.indexOfAddOn(a.id) != null)
              product.indexOfAddOn(a.id)!,
        ];
  final auth = Provider.of<KioskAuthProvider>(context, listen: false);
  KioskCustomizeAnalytics.instance.track(
    KioskCustomizeEvent.addOnDeselected,
    experience: auth.orderingExperience,
    productId: product.id,
    branchId: auth.branchId,
    deviceId: auth.deviceId,
    addOnId: addon.id,
    value: addon.name,
  );
  pp.toggleAddOnInGroup(
    index: index,
    isSingle: owner?.isSingle ?? false,
    groupIndexes: groupIndexes,
    isRequired: owner?.isRequired ?? false,
    maxSelect: owner?.max,
    defaultIndexes: defaultIndexes,
  );
}
