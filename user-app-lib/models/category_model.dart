import 'package:cloud_firestore/cloud_firestore.dart';

/// A subcategory nested inside a [CategoryModel].
class SubcategoryModel {
  final String id;
  final String name;
  final List<String> servedWith;

  const SubcategoryModel({
    required this.id,
    required this.name,
    this.servedWith = const [],
  });

  factory SubcategoryModel.fromMap(Map<String, dynamic> map) {
    return SubcategoryModel(
      id: map['id'] as String? ?? '',
      name: map['name'] as String? ?? '',
      servedWith: _servedWith(map),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'served_with': servedWith,
      };

  @override
  bool operator ==(Object other) => other is SubcategoryModel && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// A menu category stored in the `menu_categories` collection.
///
/// Subcategories are embedded directly on the category document since a
/// category can have at most 5 of them — this avoids an extra
/// collection/query round-trip and keeps them naturally scoped to
/// their parent category.
class CategoryModel {
  final String id;
  final String name;
  final List<SubcategoryModel> subcategories;
  final List<String> servedWith;

  const CategoryModel({
    required this.id,
    required this.name,
    this.subcategories = const [],
    this.servedWith = const [],
  });

  factory CategoryModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return CategoryModel.fromMap(data, id: doc.id);
  }

  factory CategoryModel.fromMap(
    Map<String, dynamic> data, {
    String? id,
  }) {
    return CategoryModel(
      id: id ?? data['id']?.toString() ?? '',
      name: data['name'] as String? ?? '',
      subcategories: (data['subcategories'] as List<dynamic>? ?? [])
          .map((raw) =>
              SubcategoryModel.fromMap(Map<String, dynamic>.from(raw as Map)))
          .toList(),
      servedWith: _servedWith(data),
    );
  }

  Map<String, dynamic> toFirestore() => {
        'name': name,
        'subcategories': subcategories.map((s) => s.toMap()).toList(),
        'served_with': servedWith,
      };

  @override
  bool operator ==(Object other) => other is CategoryModel && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

List<String> _servedWith(Map<String, dynamic> source) {
  for (final field in const [
    'served_with',
    'servedWith',
    'extras',
    'extra_product_ids',
    'extraProductIds',
  ]) {
    final value = source[field];
    if (value is List && value.isNotEmpty) {
      return value
          .map(_servedWithValue)
          .where((reference) => reference.isNotEmpty)
          .toList();
    }
  }
  return const [];
}

String _servedWithValue(dynamic value) {
  if (value is Map) {
    final product = value['product'];
    if (product is Map) return _servedWithValue(product);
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
