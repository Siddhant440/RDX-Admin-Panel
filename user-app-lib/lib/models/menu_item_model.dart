import 'package:cloud_firestore/cloud_firestore.dart';

enum DietaryType { veg, nonVeg, egg }

enum MenuItemType { main, side }

enum ServedWithTargetType { category, subcategory, item }

class ServedWithTarget {
  final ServedWithTargetType type;
  final String categoryId;
  final String categoryName;
  final String subcategoryId;
  final String subcategoryName;
  final String itemId;
  final String itemName;

  const ServedWithTarget({
    required this.type,
    required this.categoryId,
    required this.categoryName,
    this.subcategoryId = '',
    this.subcategoryName = '',
    this.itemId = '',
    this.itemName = '',
  });

  factory ServedWithTarget.fromJson(Map<String, dynamic> json) {
    final type = ServedWithTargetType.values.firstWhere(
      (value) => value.name == json['type']?.toString(),
      orElse: () => ServedWithTargetType.category,
    );
    return ServedWithTarget(
      type: type,
      categoryId: json['category_id']?.toString() ?? '',
      categoryName: json['category']?.toString() ?? '',
      subcategoryId: json['subcategory_id']?.toString() ?? '',
      subcategoryName: json['subcategory']?.toString() ?? '',
      itemId: json['item_id']?.toString() ?? '',
      itemName: json['item']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'type': type.name,
        'category_id': categoryId,
        'category': categoryName,
        'subcategory_id': subcategoryId,
        'subcategory': subcategoryName,
        'item_id': itemId,
        'item': itemName,
      };
}

/// A menu item. Category/subcategory/preparation/regionality are all
/// resolved from Firestore-backed collections rather than hardcoded lists
/// — each `*Id` field links to a document, and the plain-name field
/// (`category`, `preparation`, etc.) is denormalized at save time so
/// cards can render without an extra lookup.
class MenuItemModel {
  final String id;
  final String name;
  final String description;
  final String image;
  final List<String> images;
  final bool isAvailable;
  final bool isFeatured;
  final int sortOrder;
  final DietaryType dietaryType;
  final String preparationId;
  final String preparation;
  final String primaryCategoryId;
  final String category;
  final String subCategoryId;
  final String subCategory;
  final String regionalityId;
  final String regionality;
  final MenuItemType itemType;
  final double price;
  final bool isExtra;
  final List<ServedWithTarget> servedWithTargets;
  final List<MenuItemSize> sizes;
  final List<String> tags;
  final List<String> ingredients;
  final List<String> servedWith;
  final List<String> servedWithCategories;
  final List<String> servedWithSubcategories;
  final List<String> servedWithItems;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  MenuItemModel({
    required this.id,
    required this.name,
    required this.description,
    String? image,
    List<String>? images,
    bool? isAvailable,
    bool? isFeatured,
    this.sortOrder = 0,
    DietaryType? dietaryType,
    this.preparationId = '',
    String? preparation,
    this.primaryCategoryId = '',
    String? category,
    this.subCategoryId = '',
    String? subCategory,
    this.regionalityId = '',
    String? regionality,
    this.itemType = MenuItemType.main,
    this.price = 0,
    this.isExtra = false,
    this.servedWithTargets = const [],
    this.sizes = const [],
    this.tags = const [],
    this.ingredients = const [],
    this.servedWith = const [],
    this.servedWithCategories = const [],
    this.servedWithSubcategories = const [],
    this.servedWithItems = const [],
    this.createdAt,
    this.updatedAt,
    String? imageUrl,
    bool? available,
    bool? featuredItem,
    bool? isVeg,
    bool? showOnMobileApp,
  })  : images = _resolveImages(images),
        image = _resolveImage(images, image ?? imageUrl ?? ''),
        isAvailable = isAvailable ?? available ?? true,
        isFeatured = isFeatured ?? featuredItem ?? false,
        dietaryType = dietaryType ??
            (isVeg == true ? DietaryType.veg : DietaryType.nonVeg),
        preparation = preparation ?? '',
        category = category ?? '',
        subCategory = subCategory ?? '',
        regionality = regionality ?? '';

  String get imageUrl => image;
  List<String> get galleryImages =>
      images.isNotEmpty ? images : (image.isEmpty ? const [] : [image]);
  bool get available => isAvailable;
  bool get showOnMobileApp => true;
  bool get featuredItem => isFeatured;
  bool get isVeg => dietaryType == DietaryType.veg;
  bool get hasServedWithSelection =>
      servedWithTargets.isNotEmpty ||
      servedWithCategories.any(_isSelectedServedWithValue) ||
      servedWithSubcategories.any(_isSelectedServedWithValue) ||
      servedWithItems.any(_isSelectedServedWithValue);

  /// Configured sides and explicit extras are hidden from main lists.
  /// Having a `served_with` mapping (categories / subcategories / items)
  /// means "this item can be offered as an extra for those scopes" — it must
  /// not hide normal menu items such as pizza, noodles, or burgers that also
  /// happen to declare what they are served with.
  bool get isConfiguredExtra => isExtra || itemType == MenuItemType.side;

  /// User-app UI helpers (not stored differently in Firestore).
  String get tag => tags.isNotEmpty ? tags.first.toUpperCase() : '';
  bool get isTaggedNew => tags.any((tag) => tag.trim().toLowerCase() == 'new');
  String get dietaryTypeString => dietaryType.name; // veg | nonVeg | egg
  double get rating => 0.0;
  List<String> get preferences => const [];
  bool get hasSizes => sizes.isNotEmpty;
  bool get isDip => category.trim().toLowerCase() == 'dips';
  double get displayPrice => hasSizes
      ? sizes.map((size) => size.price).reduce((a, b) => a < b ? a : b)
      : price;

  double priceForSize(String? sizeName) {
    if (sizeName == null || sizeName.isEmpty || !hasSizes) return price;
    for (final size in sizes) {
      if (size.name == sizeName) return size.price;
    }
    return displayPrice;
  }

  MenuItemModel copyWith({
    bool? available,
    bool? showOnMobileApp,
    bool? featuredItem,
    bool? isAvailable,
    bool? isFeatured,
    bool? isExtra,
    MenuItemType? itemType,
    List<ServedWithTarget>? servedWithTargets,
    List<String>? ingredients,
    List<String>? servedWith,
    List<String>? servedWithCategories,
    List<String>? servedWithSubcategories,
    List<String>? servedWithItems,
  }) =>
      MenuItemModel(
        id: id,
        name: name,
        description: description,
        image: image,
        images: images,
        isAvailable: isAvailable ?? available ?? this.isAvailable,
        isFeatured: isFeatured ?? featuredItem ?? this.isFeatured,
        sortOrder: sortOrder,
        dietaryType: dietaryType,
        preparationId: preparationId,
        preparation: preparation,
        primaryCategoryId: primaryCategoryId,
        category: category,
        subCategoryId: subCategoryId,
        subCategory: subCategory,
        regionalityId: regionalityId,
        regionality: regionality,
        itemType: itemType ?? this.itemType,
        price: price,
        isExtra: isExtra ?? this.isExtra,
        servedWithTargets: servedWithTargets ?? this.servedWithTargets,
        sizes: sizes,
        tags: tags,
        ingredients: ingredients ?? this.ingredients,
        servedWith: servedWith ?? this.servedWith,
        servedWithCategories: servedWithCategories ?? this.servedWithCategories,
        servedWithSubcategories:
            servedWithSubcategories ?? this.servedWithSubcategories,
        servedWithItems: servedWithItems ?? this.servedWithItems,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );

  factory MenuItemModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data();
    final json =
        data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
    json['id'] = doc.id;
    return MenuItemModel.fromJson(json);
  }

  factory MenuItemModel.fromJson(Map<String, dynamic> json) {
    return MenuItemModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      image: json['image']?.toString() ?? json['image_url']?.toString() ?? '',
      images: _resolveImages(json['images']),
      isAvailable: json['is_available'] != false && json['available'] != false,
      isFeatured: json['is_featured'] == true || json['featured_item'] == true,
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
      dietaryType: _enumValue(DietaryType.values, json['dietary_type']) ??
          (json['is_veg'] == true ? DietaryType.veg : DietaryType.nonVeg),
      preparationId: json['preparation_id']?.toString() ?? '',
      preparation: json['preparation']?.toString() ?? '',
      primaryCategoryId: json['primary_category_id']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
      subCategoryId: json['sub_category_id']?.toString() ??
          json['subCategoryId']?.toString() ??
          '',
      subCategory: json['sub_category']?.toString() ??
          json['subCategory']?.toString() ??
          json['subcategory']?.toString() ??
          '',
      regionalityId: json['regionality_id']?.toString() ?? '',
      regionality: json['regionality']?.toString() ?? '',
      itemType: _menuItemType(json),
      price: (json['price'] as num?)?.toDouble() ?? 0,
      isExtra: json['is_extra'] == true ||
          json['isExtra'] == true ||
          json['is_extra_item'] == true,
      servedWithTargets: _servedWithTargets(json),
      sizes: _sizes(json['sizes']),
      tags: _strings(json['tags']),
      ingredients: _strings(json['ingredients']),
      servedWith: _servedWith(json),
      servedWithCategories: _servedWithSelection(
        json,
        const ['served_with_category', 'served_with_category_id'],
        const ['category', 'category_id', 'categoryId', 'categories'],
      ),
      servedWithSubcategories: _servedWithSelection(
        json,
        const [
          'served_with_subcategory',
          'served_with_subcategory_id',
          'served_with_sub_category_id',
        ],
        const [
          'subcategory',
          'sub_category',
          'sub_category_id',
          'subCategoryId',
          'subcategories',
        ],
      ),
      servedWithItems: _servedWithSelection(
        json,
        const [
          'served_with_items',
          'served_with_item_ids',
          'served_with_item',
          'served_with_item_id',
        ],
        const ['items', 'item', 'item_id', 'itemId', 'item_ids', 'itemIds'],
      ),
      createdAt: _timestamp(json['created_at']),
      updatedAt: _timestamp(json['updated_at']),
    );
  }

  Map<String, dynamic> toFirestore() => {
        'name': name,
        'description': description,
        'image': image,
        'images': images,
        'is_available': isAvailable,
        'is_featured': isFeatured,
        'sort_order': sortOrder,
        'dietary_type': dietaryType.name,
        'preparation_id': preparationId,
        'preparation': preparation,
        'primary_category_id': primaryCategoryId,
        'category': category,
        'sub_category_id': subCategoryId,
        'sub_category': subCategory,
        'regionality_id': regionalityId,
        'regionality': regionality,
        'item_type': itemType.name,
        'price': price,
        'is_extra': isExtra,
        'served_with_targets':
            servedWithTargets.map((target) => target.toJson()).toList(),
        'sizes': sizes.map((size) => size.toJson()).toList(),
        'tags': tags,
        'ingredients': ingredients,
        'served_with': hasServedWithSelection
            ? {
                'category': servedWithCategories,
                'subcategory': servedWithSubcategories,
                'items': servedWithItems,
              }
            : servedWith,
      };

  Map<String, dynamic> toJson() => toFirestore();

  static T? _enumValue<T extends Enum>(List<T> values, dynamic value) {
    for (final item in values) {
      if (item.name == value) return item;
    }
    return null;
  }

  static MenuItemType _menuItemType(Map<String, dynamic> json) {
    for (final type in MenuItemType.values) {
      if (type.name == json['item_type']?.toString()) return type;
    }
    final targets = json['served_with_targets'];
    final hasLegacyTarget =
        (json['served_with_category_id']?.toString() ?? '').isNotEmpty;
    return (targets is List && targets.isNotEmpty) || hasLegacyTarget
        ? MenuItemType.side
        : MenuItemType.main;
  }

  static List<ServedWithTarget> _servedWithTargets(
    Map<String, dynamic> json,
  ) {
    final rawTargets = json['served_with_targets'];
    if (rawTargets is! List) return const [];
    return rawTargets
        .whereType<Map>()
        .map((target) =>
            ServedWithTarget.fromJson(Map<String, dynamic>.from(target)))
        .toList();
  }

  static List<String> _strings(dynamic value) => value is List
      ? value
          .map((item) => item.toString())
          .where((item) => item.isNotEmpty)
          .toList()
      : const [];

  static List<String> _resolveImages(dynamic values) => values is List
      ? values
          .map((value) => value?.toString().trim() ?? '')
          .where((value) => value.isNotEmpty)
          .take(3)
          .toList(growable: false)
      : const [];

  static String _resolveImage(List<String>? values, String fallback) {
    final gallery = _resolveImages(values);
    return gallery.isNotEmpty ? gallery.first : fallback;
  }

  static List<String> _servedWith(Map<String, dynamic> source) {
    for (final field in const [
      'served_with',
      'servedWith',
      'served_with_ids',
      'servedWithIds',
    ]) {
      final value = source[field];
      if (value is List && value.isNotEmpty) {
        return value
            .map(_servedWithValue)
            .where((item) => item.isNotEmpty)
            .toList();
      }
    }
    return const [];
  }

  static List<String> _servedWithSelection(
    Map<String, dynamic> source,
    List<String> rootFields,
    List<String> mappingFields,
  ) {
    for (final field in rootFields) {
      if (source.containsKey(field)) {
        return _selectionValues(source[field]);
      }
    }

    final mapping = source['served_with'] ?? source['servedWith'];
    if (mapping is! Map) return const [];
    final values = Map<String, dynamic>.from(mapping);
    for (final field in mappingFields) {
      if (values.containsKey(field)) {
        return _selectionValues(values[field]);
      }
    }
    return const [];
  }

  static List<String> _selectionValues(dynamic value) {
    if (value is List) {
      return value
          .expand(_selectionValues)
          .where((entry) => entry.isNotEmpty)
          .toList();
    }
    if (value is Map) {
      final selection = Map<String, dynamic>.from(value);
      for (final key in const ['id', 'value', 'name', 'label']) {
        final nested = selection[key];
        if (nested != null && nested is! Map && nested is! List) {
          return _selectionValues(nested);
        }
      }
      return const [];
    }
    return value == null ? const [] : [value.toString().trim()];
  }

  static bool _isSelectedServedWithValue(String value) =>
      value.trim().isNotEmpty && value.trim().toLowerCase() != 'all';

  static String _servedWithValue(dynamic value) {
    if (value is Map) {
      final nestedProduct = value['product'];
      if (nestedProduct is Map) return _servedWithValue(nestedProduct);
      return (value['product_id'] ??
                  value['productId'] ??
                  value['item_id'] ??
                  value['itemId'] ??
                  value['id'] ??
                  value['name'] ??
                  value['product_name'] ??
                  value['productName'])
              ?.toString()
              .trim() ??
          '';
    }
    return value.toString().trim();
  }

  static List<MenuItemSize> _sizes(dynamic value) => value is List
      ? value
          .whereType<Map>()
          .map((item) => MenuItemSize.fromJson(
                Map<String, dynamic>.from(item),
              ))
          .where((size) => size.name.isNotEmpty)
          .toList()
      : const [];

  static DateTime? _timestamp(dynamic value) => value is Timestamp
      ? value.toDate()
      : value is DateTime
          ? value
          : DateTime.tryParse(value?.toString() ?? '');
}

class MenuItemSize {
  final String name;
  final double price;

  const MenuItemSize({required this.name, required this.price});

  factory MenuItemSize.fromJson(Map<String, dynamic> json) => MenuItemSize(
        name: json['name']?.toString().trim() ?? '',
        price: (json['price'] as num?)?.toDouble() ?? 0,
      );

  Map<String, dynamic> toJson() => {'name': name, 'price': price};
}
