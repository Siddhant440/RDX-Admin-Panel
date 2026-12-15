import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/inventory_category_model.dart';
import '../models/inventory_page.dart';
import 'admin_success_notification_service.dart';

class InventoryCategoryService {
  InventoryCategoryService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  // Change this value to adjust how many inventory categories each request loads.
  static const int categoryPageSize = 10;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('inventory_categories');

  Future<List<InventoryCategoryModel>> fetchCategories() async {
    final snapshot = await _col.get();
    final categories = snapshot.docs
        .map(InventoryCategoryModel.fromFirestore)
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    return categories;
  }

  Future<InventoryPage<InventoryCategoryModel>> fetchCategoryPage({
    InventoryPageCursor? cursor,
  }) async {
    Query<Map<String, dynamic>> query = _col
        .orderBy('name')
        .orderBy(FieldPath.documentId)
        .limit(categoryPageSize);
    if (cursor != null) {
      query = query.startAfter([cursor.name, cursor.id]);
    }

    final snapshot = await query.get();
    final items =
        snapshot.docs.map(InventoryCategoryModel.fromFirestore).toList();
    final lastItem = items.isEmpty ? null : items.last;
    return InventoryPage(
      items: items,
      cursor: lastItem == null
          ? cursor
          : InventoryPageCursor(name: lastItem.name, id: lastItem.id),
      hasMore: items.length == categoryPageSize,
    );
  }

  Stream<List<InventoryCategoryModel>> streamCategories() {
    return _col.snapshots().map((snapshot) {
      final categories = snapshot.docs
          .map(InventoryCategoryModel.fromFirestore)
          .toList()
        ..sort((a, b) => a.name.compareTo(b.name));
      return categories;
    });
  }

  Future<InventoryCategoryModel> createCategory({required String name}) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Category name cannot be empty.');
    }

    final slug = await _uniqueSlug(_slugify(trimmed));
    await _col.doc(slug).set({
      'name': trimmed,
      'created_at': FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    });

    AdminSuccessNotificationService.show(
      'Inventory category created successfully.',
    );
    return InventoryCategoryModel(id: slug, name: trimmed);
  }

  Future<void> updateCategory(InventoryCategoryModel category) async {
    if (category.id.trim().isEmpty) {
      throw ArgumentError('Cannot update a category without an ID.');
    }
    await _col.doc(category.id).update({
      'name': category.name,
      'updated_at': FieldValue.serverTimestamp(),
    });
    AdminSuccessNotificationService.show(
      'Inventory category updated successfully.',
    );
  }

  Future<void> deleteCategory(String id) async {
    if (id.trim().isEmpty) {
      throw ArgumentError('Cannot delete a category without an ID.');
    }
    await _col.doc(id).delete();
    AdminSuccessNotificationService.show(
      'Inventory category deleted successfully.',
    );
  }

  String _slugify(String value) {
    final slug = value
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r"[^a-z0-9\s-]"), '')
        .replaceAll(RegExp(r'\s+'), '-')
        .replaceAll(RegExp(r'-+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');
    return slug.isEmpty ? 'category' : slug;
  }

  Future<String> _uniqueSlug(String baseSlug) async {
    var slug = baseSlug;
    var suffix = 2;
    while ((await _col.doc(slug).get()).exists) {
      slug = '$baseSlug-$suffix';
      suffix++;
    }
    return slug;
  }
}
