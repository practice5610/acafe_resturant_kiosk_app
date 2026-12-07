import 'dart:convert';

/// Parses a `note_suggestions`-style value into a clean list of strings.
///
/// Tolerant of the shapes the API can send: a real JSON array (already decoded
/// to a `List`), a JSON-encoded string (`'["No nuts","Less ice"]'`), or a plain
/// comma-separated string. Blank entries are dropped.
List<String> parseNoteSuggestions(dynamic raw) {
  if (raw == null) return const [];
  dynamic value = raw;
  if (value is String) {
    final String trimmed = value.trim();
    if (trimmed.isEmpty) return const [];
    if (trimmed.startsWith('[')) {
      try {
        value = jsonDecode(trimmed);
      } catch (_) {
        value = trimmed.split(',');
      }
    } else {
      value = trimmed.split(',');
    }
  }
  if (value is List) {
    return [
      for (final dynamic e in value)
        if ('$e'.trim().isNotEmpty) '$e'.trim(),
    ];
  }
  return const [];
}

class ProductModel {
  int? totalSize;
  int? limit;
  int? offset;
  double? productMaxPrice;
  List<Product>? products;

  ProductModel(
      {int? totalSize, int? limit, int? offset, List<Product>? products, double? productMaxPrice}) {
    totalSize = totalSize;
    limit = limit;
    offset = offset;
    products = products;
    productMaxPrice = productMaxPrice;
  }

  ProductModel.fromJson(Map<String, dynamic> json) {
    totalSize = int.tryParse('${json['total_size']}');
    limit = int.tryParse('${json['limit']}');
    offset = int.tryParse('${json['offset']}');

    if(json.containsKey('product_max_price')) {
      productMaxPrice = double.tryParse('${json['product_max_price']}');

    }

    if (json['products'] != null) {
      products = [];
      for (final dynamic v in json['products']) {
        try {
          if (v is Map<String, dynamic>) {
            products!.add(Product.fromJson(v));
          } else if (v is Map) {
            products!.add(Product.fromJson(Map<String, dynamic>.from(v)));
          }
        } catch (_) {
          // Skip a single corrupt product rather than blanking the kiosk menu.
        }
      }
    }
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['total_size'] = totalSize;
    data['limit'] = limit;
    data['limit'] = limit;
    data['product_max_price'] = productMaxPrice;
    if (products != null) {
      data['products'] = products!.map((v) => v.toJson()).toList();
    }
    return data;
  }
}

class Product {
  int? _id;
  String? _name;
  String? _description;
  String? _image;
  double? _price;
  List<Variation>? _variations;
  List<AddOns>? _addOns;
  List<AddOnGroup>? _addOnGroups;
  double? _tax;
  int? _status;
  String? _createdAt;
  String? _updatedAt;
  List<String>? _attributes;
  List<CategoryId>? _categoryIds;
  List<ChoiceOption>? _choiceOptions;
  double? _discount;
  String? _discountType;
  String? _taxType;
  int? _setMenu;
  BranchProduct? _branchProduct;
  double? _mainPrice;
  bool? _isChanged;
  String? _changeReason;

  Product(
      {int? id,
        String? name,
        String? description,
        String? image,
        double? price,
        List<Variation>? variations,
        List<AddOns>? addOns,
        List<AddOnGroup>? addOnGroups,
        double? tax,
        int? status,
        String? createdAt,
        String? updatedAt,
        List<String>? attributes,
        List<CategoryId>? categoryIds,
        List<ChoiceOption>? choiceOptions,
        double? discount,
        String? discountType,
        String? taxType,
        int? setMenu,
        BranchProduct? branchProduct,
        double? mainPrice,
        bool? isChanged,
        String? changeReason,
        int? halalStatus,
        this.tags,
      }) {
    _id = id;
    _name = name;
    _description = description;
    _image = image;
    _price = price;
    _variations = variations;
    _addOns = addOns;
    _addOnGroups = addOnGroups;
    _tax = tax;
    _status = status;
    _createdAt = createdAt;
    _updatedAt = updatedAt;
    _attributes = attributes;
    _categoryIds = categoryIds;
    _choiceOptions = choiceOptions;
    _discount = discount;
    _discountType = discountType;
    _taxType = taxType;
    _setMenu = setMenu;
    _branchProduct = branchProduct;
    _mainPrice = mainPrice;
    _isChanged = isChanged;
    _changeReason = changeReason;
  }

  int? get id => _id;
  String? get name => _name;
  String? get description => _description;
  String? get image => _image;
  double? get price => _price;
  List<Variation>? get variations => _variations;
  List<AddOns>? get addOns => _addOns;
  List<AddOnGroup>? get addOnGroups => _addOnGroups;
  List<AddOnGroup> get effectiveAddOnGroups {
    if (_addOnGroups != null && _addOnGroups!.isNotEmpty) {
      return _addOnGroups!;
    }
    if (_addOns != null && _addOns!.isNotEmpty) {
      return [
        AddOnGroup(
          selectionType: 'multi',
          isRequired: false,
          min: 0,
          addons: _addOns!,
        ),
      ];
    }
    return [];
  }

  /// [AddOnGroup.showsStepper] for the group that owns [addon].
  bool addOnShowsStepper(AddOns addon) {
    for (final AddOnGroup group in effectiveAddOnGroups) {
      for (final AddOns member in group.addons) {
        if (member.id == addon.id) return group.showsStepper(member);
      }
    }
    return !addon.isDefault && (addon.allowQuantity ?? true);
  }

  int? indexOfAddOn(int? id) {
    if (id == null || _addOns == null) {
      return null;
    }
    for (int i = 0; i < _addOns!.length; i++) {
      if (_addOns![i].id == id) {
        return i;
      }
    }
    return null;
  }

  double? get tax => _tax;
  int? get status => _status;
  String? get createdAt => _createdAt;
  String? get updatedAt => _updatedAt;
  List<String>? get attributes => _attributes;
  List<CategoryId>? get categoryIds => _categoryIds;
  // List<ChoiceOption> get choiceOptions => _choiceOptions;
  double? get discount => _discount;
  String? get discountType => _discountType;
  String? get taxType => _taxType;
  int? get setMenu => _setMenu;
  String? productType;

  /// Kitchen station this product is made at: `bar` (drinks), `kitchen`
  /// (food) or `merchandise`. Set server-side and used by the kiosk to tell
  /// food from drink — see [KioskCourse].
  String? area;

  /// How often this product has been ordered. Drives the order of the kiosk's
  /// upsell suggestions, so the kiosk offers what people actually buy.
  int? popularityCount;

  /// Merchandising / search tags from the product create screen (Popular,
  /// Signature, Seasonal, …). Used by the kiosk filter pills.
  List<ProductTag>? tags;

  /// Per-product kitchen-note quick-add suggestions, configured on the product
  /// create screen (`note_suggestions`). Drives the "Quick Add" chips in the POS
  /// Add Note dialog; null/empty means the product offers no quick notes.
  List<String>? noteSuggestions;
  BranchProduct? get branchProduct => _branchProduct;
  bool? get isChanged => _isChanged;
  String? get changeReason => _changeReason;

  Product.fromJson(Map<String, dynamic> json) {
    _id = json['id'];
    _name = json['name'];
    _description = json['description'];
    _image = json['image'];
    _price = _readDouble(json['price']);
    if (json['variations'] != null) {
      _variations = [];
      json['variations'].forEach((v) {
        if(!v.containsKey('price')){
          _variations!.add(Variation.fromJson(v));
        }

      });
    }
    if (json['add_ons'] != null) {
      _addOns = [];
     try{
       json['add_ons'].forEach((v) {
         _addOns!.add(AddOns.fromJson(v));
       });

     }catch(e){
       _addOns = [];
     }
    }
    if (json['add_on_groups'] != null) {
      _addOnGroups = [];
      try {
        json['add_on_groups'].forEach((v) {
          _addOnGroups!.add(AddOnGroup.fromJson(v));
        });
      } catch (e) {
        _addOnGroups = [];
      }
    }
    _tax = _readDouble(json['tax']);
    _status = json['status'] ?? 0;
    area = json['area']?.toString();
    popularityCount = json['popularity_count'] is int
        ? json['popularity_count'] as int
        : int.tryParse('${json['popularity_count']}');
    _createdAt = json['created_at'];
    _updatedAt = json['updated_at'];
    final dynamic rawAttributes = json['attributes'];
    if (rawAttributes is List) {
      _attributes = rawAttributes.map((e) => '$e').toList();
    } else {
      _attributes = <String>[];
    }
    if (json['category_ids'] != null) {
      _categoryIds = [];
      json['category_ids'].forEach((v) {
        _categoryIds!.add(CategoryId.fromJson(v));
      });
    }
    if (json['choice_options'] != null) {
      _choiceOptions = [];
      json['choice_options'].forEach((v) {
        _choiceOptions!.add(ChoiceOption.fromJson(v));
      });
    }
    _discount = _readDouble(json['discount']);
    _discountType = json['discount_type'];
    _taxType = json['tax_type'];
    _setMenu = json['set_menu'];
    productType=  json["product_type"];
    if(json['branch_product'] != null) {
      _branchProduct =  BranchProduct.fromJson(json['branch_product']);
      _copyOptionAllergens(_variations, _branchProduct!.variations);
      _price = _branchProduct!.price ?? _price;
      _discount = _branchProduct!.discount ?? _discount;
      _discountType = _branchProduct!.discountType ?? _discountType;

    }else{
      _branchProduct = null;
    }
    _mainPrice = _readDouble(json['price']);

    if(json.containsKey('is_changed')){
      _isChanged = '${json['is_changed']}'.contains('1');
    }

    if(json.containsKey('change_reason')){
      _changeReason = json['change_reason'];
    }

    if (json['tags'] is List) {
      tags = [];
      for (final dynamic v in json['tags']) {
        if (v is Map) {
          tags!.add(ProductTag.fromJson(Map<String, dynamic>.from(v)));
        } else if (v is String && v.trim().isNotEmpty) {
          tags!.add(ProductTag(tag: v));
        }
      }
    }
    noteSuggestions = parseNoteSuggestions(json['note_suggestions']);
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['id'] = _id;
    data['name'] = _name;
    data['description'] = _description;
    data['image'] = _image;
    data['price'] = _price;
    if (_variations != null) {
      data['variations'] = _variations!.map((v) => v.toJson()).toList();
    }


    if (_addOns != null) {
      data['add_ons'] = _addOns!.map((v) => v.toJson()).toList();
    }
    if (_addOnGroups != null) {
      data['add_on_groups'] = _addOnGroups!.map((v) => v.toJson()).toList();
    }
    data['tax'] = _tax;
    data['status'] = _status;
    data['area'] = area;
    data['popularity_count'] = popularityCount;
    data['created_at'] = _createdAt;
    data['updated_at'] = _updatedAt;
    data['attributes'] = _attributes;
    if (_categoryIds != null) {
      data['category_ids'] = _categoryIds!.map((v) => v.toJson()).toList();
    }
    if (_choiceOptions != null) {
      data['choice_options'] =
          _choiceOptions!.map((v) => v.toJson()).toList();
    }
    data['discount'] = _discount;
    data['discount_type'] = _discountType;
    data['tax_type'] = _taxType;
    data['set_menu'] = _setMenu;
    data['main_price'] = _mainPrice;
    data['branch_product'] = _branchProduct;
    if (tags != null) {
      data['tags'] = tags!.map((t) => t.toJson()).toList();
    }
    // The menu disk cache round-trips through toJson/fromJson; without this
    // the POS Add Note dialog loses its Quick Add chips after any reload.
    data['note_suggestions'] = noteSuggestions ?? const <String>[];
    return data;
  }
}

/// The API declares option allergens on the top-level `variations` only, while
/// the branch pivot's structure is what gets drawn when it is non-empty. Carry
/// them across by group name + option label, the key the backend stores.
void _copyOptionAllergens(List<Variation>? from, List<Variation>? to) {
  String key(String? group, String? label) =>
      '${group?.trim().toLowerCase()}\n${label?.trim().toLowerCase()}';
  final Map<String, List<ProductTag>> known = {
    for (final Variation group in from ?? const <Variation>[])
      for (final VariationValue value
          in group.variationValues ?? const <VariationValue>[])
        if (value.allergens.isNotEmpty)
          key(group.name, value.level): value.allergens,
  };
  if (known.isEmpty) return;
  for (final Variation group in to ?? const <Variation>[]) {
    for (final VariationValue value
        in group.variationValues ?? const <VariationValue>[]) {
      if (value.allergens.isEmpty) {
        value.allergens = known[key(group.name, value.level)] ?? const [];
      }
    }
  }
}

List<ProductTag> _readAllergens(dynamic raw) => [
      if (raw is List)
        for (final dynamic v in raw)
          if (v is Map) ProductTag.fromJson(Map<String, dynamic>.from(v)),
    ];

class ProductTag {
  int? id;
  String? tag;
  String? color;
  bool? isKioskFilter;

  /// Marks this tag as an allergen declaration (Egg, Gluten, Dairy, Nuts, Soy)
  /// rather than a merchandising pill. Drives the kiosk allergen filter — see
  /// `kiosk_allergen.dart`. Mutually exclusive with [isKioskFilter] in the
  /// seeded data, and the kiosk treats it that way.
  bool? isAllergen;
  int? sortOrder;

  ProductTag({
    this.id,
    this.tag,
    this.color,
    this.isKioskFilter,
    this.isAllergen,
    this.sortOrder,
  });

  ProductTag.fromJson(Map<String, dynamic> json) {
    id = json['id'] is int ? json['id'] as int : int.tryParse('${json['id']}');
    tag = json['tag']?.toString();
    color = json['color']?.toString();
    final dynamic filter = json['is_kiosk_filter'];
    isKioskFilter = filter == true || filter == 1 || filter == '1';
    final dynamic allergen = json['is_allergen'];
    isAllergen = allergen == true || allergen == 1 || allergen == '1';
    sortOrder = json['sort_order'] is int
        ? json['sort_order'] as int
        : int.tryParse('${json['sort_order']}');
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'tag': tag,
      'color': color,
      'is_kiosk_filter': isKioskFilter,
      'is_allergen': isAllergen,
      'sort_order': sortOrder,
    };
  }
}
class BranchProduct {
  int? id;
  int? productId;
  int? branchId;
  double? price;
  bool? isAvailable;
  List<Variation>? variations;
  double? discount;
  String? discountType;
  int? stock;
  int? soldQuantity;
  String? stockType;
  int? halalStatus;


  BranchProduct({
    this.id,
    this.productId,
    this.branchId,
    this.isAvailable,
    this.variations,
    this.price,
    this.discount,
    this.discountType,
    this.stockType,
    this.soldQuantity,
    this.stock,
    this.halalStatus
  });

  BranchProduct.fromJson(Map<String, dynamic> json) {
    id = json['id'];
    productId = json['product_id'];
    branchId = json['branch_id'];
    price = double.tryParse('${json['price']}');
    isAvailable = ('${json['is_available']}' == '1') || '${json['is_available']}' == 'true';
    if (json['variations'] != null) {
      variations = [];
      json['variations'].forEach((v) {
        if(!v.containsKey('price')){
          variations!.add(Variation.fromJson(v));
        }

      });
    }
    discount = _readDouble(json['discount']) ?? 0;
    discountType = json['discount_type'];
    stockType = json['stock_type'];
    stock = json['stock'];
    soldQuantity = json['sold_quantity'];
    halalStatus = int.tryParse('${json['halal_status']}');
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['id'] = id;
    data['product_id'] = productId;
    data['branch_id'] = branchId;
    data['is_available'] = isAvailable;
    data['variations'] = variations;
    data['price'] = price;
    data['discount'] = discount;
    data['discount_type'] = discountType;
    data['stock'] = stock;
    data['stock_type'] = stockType;
    data['sold_quantity'] = soldQuantity;
    return data;
  }
}
class VariationValue {
  String? level;
  double? optionPrice;
  String? image;
  List<ProductTag> allergens = const [];

  /// Complimentary: this option takes part in its group's free allowance
  /// (see [Variation.freeLimit]). False / missing = always its normal price.
  bool isComplimentary = false;

  VariationValue(
      {this.level, this.optionPrice, this.image, this.allergens = const [],
      this.isComplimentary = false});

  VariationValue.fromJson(Map<String, dynamic> json) {
    level = json['label']?.toString();
    optionPrice = double.tryParse('${json['optionPrice']}') ?? 0;
    image = json['image']?.toString();
    allergens = _readAllergens(json['allergens']);
    isComplimentary = _readComplimentary(json['is_complimentary']);
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['label'] = level;
    if (isComplimentary) {
      data['is_complimentary'] = true;
    }
    if (allergens.isNotEmpty) {
      data['allergens'] = allergens.map((t) => t.toJson()).toList();
    }
    data['optionPrice'] = optionPrice;
    if (image != null && image!.isNotEmpty) {
      data['image'] = image;
    }
    return data;
  }
}



class Variation {
  String? name;

  /// Customer-facing prompt the admin wrote for this group (Heading Text).
  /// Null on data saved before headings existed — screens fall back to [name].
  String? headingText;
  int? min;
  int? max;
  bool? isRequired;
  bool? isMultiSelect;
  List<VariationValue>? variationValues;

  /// Complimentary: how many of the group's complimentary options are free.
  /// 0 / missing = the group has no free allowance.
  int freeLimit = 0;

  Variation({
    this.name, this.headingText, this.min, this.max,
    this.isRequired, this.variationValues,
    this.isMultiSelect, this.freeLimit = 0,
  });

  Variation.fromJson(Map<String, dynamic> json) {
    name = json['name']?.toString();
    headingText = json['heading_text']?.toString();
    isMultiSelect = '${json['type']}' == 'multi';
    min = isMultiSelect!
        ? (int.tryParse('${json['min']}') ?? 0)
        : 0;
    max = isMultiSelect!
        ? (int.tryParse('${json['max']}') ?? 0)
        : 0;
    isRequired = '${json['required']}' == 'on';
    freeLimit = _readFreeLimit(json['free_limit']);
    if (json['values'] != null) {
      variationValues = [];
      json['values'].forEach((v) {
        if (v is Map) {
          variationValues!
              .add(VariationValue.fromJson(Map<String, dynamic>.from(v)));
        }
      });
    }
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['name'] = name;
    data['heading_text'] = headingText;
    data['type'] = isMultiSelect! ? 'multi' : 'single';
    data['min'] = min;
    data['max'] = max;
    data['required'] = isRequired! ? 'on' : 'off';
    if (freeLimit > 0) {
      data['free_limit'] = freeLimit;
    }
    if (variationValues != null) {
      data['values'] = variationValues!.map((v) => v.toJson()).toList();
    }

    return data;
  }
}

/// Only `true`, `1`, `"1"`, `"true"` and `"on"` mean complimentary.
bool _readComplimentary(dynamic raw) {
  if (raw is bool) return raw;
  if (raw is num) return raw == 1;
  final s = '$raw'.toLowerCase();
  return s == '1' || s == 'true' || s == 'on';
}

int _readFreeLimit(dynamic raw) {
  final n = int.tryParse('$raw') ?? 0;
  return n > 0 ? n : 0;
}

class AddOns {
  int? _id;
  String? _name;
  double? _price;
  String? _createdAt;
  String? _updatedAt;
  double? _tax; // percentage
  String? _image;
  bool _isDefault = false;
  bool? _allowQuantity;
  int? _maxQuantity;
  List<ProductTag> _allergens = const [];
  double? _lineTotal;
  bool _isSplit = false;
  bool _isComplimentary = false;

  AddOns({int? id, String? name, double? price, String? createdAt, String? updatedAt, double? tax, String? image,
        bool isDefault = false, List<ProductTag> allergens = const [], bool? allowQuantity, int? maxQuantity,
        double? lineTotal, bool isSplit = false, bool isComplimentary = false}) {
    _isComplimentary = isComplimentary;
    _allergens = allergens;
    _lineTotal = lineTotal;
    _isSplit = isSplit;
    _id = id;
    _name = name;
    _price = price;
    _createdAt = createdAt;
    _updatedAt = updatedAt;
    _tax = tax;
    _image = image;
    _allowQuantity = allowQuantity;
    _maxQuantity = maxQuantity;
    _isDefault = isDefault;
  }

  int? get id => _id;
  String? get name => _name;
  double? get price => _price;
  String? get createdAt => _createdAt;
  String? get updatedAt => _updatedAt;
  double? get tax => _tax;
  String? get image => _image;
  bool get hasImage => _image != null && _image!.isNotEmpty && _image != 'def.png';

  /// Comes with the product: auto-selected the moment the customize sheet
  /// opens, never chargeable, and the customer cannot turn it off.
  bool get isDefault => _isDefault;

  /// Complimentary: takes part in its group's free allowance (see
  /// [AddOnGroup.freeLimit]). A default is included already, so it never does.
  bool get isComplimentary => _isComplimentary && !_isDefault;

  /// Admin's "Allow quantity" choice. Null when the API did not send one, and
  /// the group's selection type decides — see [AddOnGroup.showsStepper].
  bool? get allowQuantity => _allowQuantity;

  /// Most portions of this add-on on one line. Null means no limit (also what
  /// older servers send), so nothing changes until an admin sets one.
  int? get maxQuantity => _maxQuantity;

  List<ProductTag> get allergens => _allergens;

  /// A sold, partly-free add-on (some portions free, the rest charged) arrives
  /// as one entry whose unit price would be an invented average. The server
  /// sends the exact charge for all its portions instead; the till shows that
  /// and the quantity, never a unit price. Null/false for everything else, so
  /// ordinary add-ons read exactly as before.
  double? get lineTotal => _lineTotal;
  bool get isSplit => _isSplit && _lineTotal != null;

  /// What this add-on adds to the line. A default is included in the product
  /// price, so it adds nothing — mirrors AddOn::effectivePrice() server-side,
  /// which is what actually gets written to the order.
  double get effectivePrice => _isDefault ? 0 : (_price ?? 0);

  AddOns.fromJson(Map<String, dynamic> json) {
    _id = json['id'] is int ? json['id'] as int : int.tryParse('${json['id']}');
    _name = json['name']?.toString();
    _price = double.tryParse('${json['price']}') ?? 0;
    _createdAt = json['created_at']?.toString();
    _updatedAt = json['updated_at']?.toString();
    _tax = double.tryParse('${json['tax']}');
    _image = json['image']?.toString();
    // The API casts this to a real bool, but older payloads (and the local
    // toJson round-trip below) can carry 1 / "1" — accept all three.
    _isDefault = json['is_default'] == true || '${json['is_default']}' == '1';
    _allowQuantity = json['allow_quantity'] == null
        ? null
        : json['allow_quantity'] == true || '${json['allow_quantity']}' == '1';
    final int? max = int.tryParse('${json['max_quantity']}');
    _maxQuantity = max != null && max >= 1 ? max : null;
    _allergens = _readAllergens(json['allergens']);
    _lineTotal = json['line_total'] == null ? null : double.tryParse('${json['line_total']}');
    _isSplit = json['split'] == true;
    _isComplimentary = _readComplimentary(json['is_complimentary']);
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['id'] = _id;
    data['name'] = _name;
    data['price'] = _price;
    data['created_at'] = _createdAt;
    data['updated_at'] = _updatedAt;
    data['tax'] = _tax;
    data['image'] = _image;
    data['is_default'] = _isDefault;
    if (_allowQuantity != null) data['allow_quantity'] = _allowQuantity;
    if (_maxQuantity != null) data['max_quantity'] = _maxQuantity;
    if (_isComplimentary) data['is_complimentary'] = true;
    if (_lineTotal != null && _isSplit) {
      data['line_total'] = _lineTotal;
      data['split'] = true;
    }
    if (_allergens.isNotEmpty) {
      data['allergens'] = _allergens.map((t) => t.toJson()).toList();
    }
    return data;
  }
}

class AddOnGroup {
  int? id;
  String? name;

  /// See [Variation.headingText].
  String? headingText;
  String? selectionType;
  bool isRequired;
  int min;
  int? max;
  List<AddOns> addons;

  /// Complimentary: how many portions of the group's complimentary add-ons are
  /// free per unit sold. 0 / missing = no free allowance.
  int freeLimit;

  AddOnGroup({
    this.id,
    this.name,
    this.headingText,
    this.selectionType = 'multi',
    this.isRequired = false,
    this.min = 0,
    this.max,
    this.addons = const [],
    this.freeLimit = 0,
  });

  bool get isSingle => selectionType == 'single';

  /// Whether Max is reached. Included (default) add-ons do not count.
  bool isAtMax(Set<int> selectedIds) =>
      !isSingle &&
      (max ?? 0) > 0 &&
      addons.where((a) => !a.isDefault && selectedIds.contains(a.id)).length >=
          max!;

  /// Whether [addon] cannot be added to [selectedIds] because Max is reached.
  bool blocks(AddOns addon, Set<int> selectedIds) =>
      !addon.isDefault &&
      !selectedIds.contains(addon.id) &&
      isAtMax(selectedIds);

  /// How many options Required / Min ask for.
  int get minimum => !(isRequired || min > 0)
      ? 0
      : (isSingle || min < 1 ? 1 : min);

  /// Defaults satisfy Min: the product comes with them.
  bool meetsMin(Set<int> selectedIds) =>
      addons.where((a) => a.isDefault || selectedIds.contains(a.id)).length >=
      minimum;

  /// Whether a selected [addon] gets a plus/minus stepper. A default never
  /// does; otherwise the admin's flag wins, and without one only
  /// multiple-choice groups have it.
  bool showsStepper(AddOns addon) =>
      !addon.isDefault && (addon.allowQuantity ?? !isSingle);

  AddOnGroup.fromJson(Map<String, dynamic> json)
      : id = json['id'],
        name = json['name'],
        headingText = json['heading_text']?.toString(),
        selectionType = json['selection_type'] ?? 'multi',
        isRequired = json['is_required'] == true || '${json['is_required']}' == '1',
        min = int.tryParse('${json['min']}') ?? 0,
        max = json['max'] == null ? null : int.tryParse('${json['max']}'),
        freeLimit = _readFreeLimit(json['free_limit']),
        addons = [] {
    if (json['addons'] != null) {
      json['addons'].forEach((v) {
        addons.add(AddOns.fromJson(v));
      });
    }
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'heading_text': headingText,
      'selection_type': selectionType,
      'is_required': isRequired,
      'min': min,
      'max': max,
      if (freeLimit > 0) 'free_limit': freeLimit,
      'addons': addons.map((v) => v.toJson()).toList(),
    };
  }
}

class CategoryId {
  String? _id;

  CategoryId({String? id}) {
    _id = id;
  }

  String? get id => _id;

  CategoryId.fromJson(Map<String, dynamic> json) {
    _id = json['id'].toString();
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['id'] = _id;
    return data;
  }
}

class ChoiceOption {
  String? _name;
  String? _title;
  List<String>? _options;

  ChoiceOption({String? name, String? title, List<String>? options}) {
    _name = name;
    _title = title;
    _options = options;
  }

  String? get name => _name;
  String? get title => _title;
  List<String>? get options => _options;

  ChoiceOption.fromJson(Map<String, dynamic> json) {
    _name = json['name'];
    _title = json['title'];
    final dynamic rawOptions = json['options'];
    if (rawOptions is List) {
      _options = rawOptions.map((e) => '$e').toList();
    } else {
      _options = <String>[];
    }
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['name'] = _name;
    data['title'] = _title;
    data['options'] = _options;
    return data;
  }
}

/// Null-safe number reader for API payloads where ints, doubles, strings and
/// nulls are all common. Never throws — missing values become null.
double? _readDouble(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse('$value');
}
