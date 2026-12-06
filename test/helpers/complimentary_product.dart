import 'package:acafe_customer/common/models/product_model.dart';

/// Toppings (options): first 2 free. Sauces (add-ons): first 2 portions free.
/// Strawberry and Cream are never free; Ice is included.
Product complimentaryProduct({bool free = true}) {
  AddOns a(int id, String name, double price,
          {bool comp = false, bool isDefault = false}) =>
      AddOns(id: id, name: name, price: price, tax: 0, isDefault: isDefault,
          isComplimentary: free && comp, allowQuantity: true);
  VariationValue v(String level, double price, {bool comp = false}) =>
      VariationValue(level: level, optionPrice: price, isComplimentary: free && comp);
  final List<AddOns> sauces = [
    a(1, 'Caramel', 1.10, comp: true),
    a(2, 'Syrup', 1.50, comp: true),
    a(3, 'Cream', 0.90),
    a(4, 'Ice', 0.50, isDefault: true),
  ];
  return Product(
    id: 62, name: 'Sharing Box', description: '', image: '', price: 10, tax: 0,
    discount: 0, discountType: 'amount', taxType: 'amount',
    addOns: sauces,
    addOnGroups: [
      AddOnGroup(id: 1, name: 'Sauces', addons: sauces, freeLimit: free ? 2 : 0),
    ],
    variations: [
      Variation(
        name: 'Toppings', min: 0, max: 4, isRequired: false, isMultiSelect: true,
        freeLimit: free ? 2 : 0,
        variationValues: [
          v('Nutella', 1.10, comp: true),
          v('Lotus', 1.50, comp: true),
          v('Honey', 0.90, comp: true),
          v('Strawberry', 2.00),
        ],
      ),
    ],
  );
}
