import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/menu_item_model.dart';
import 'admin_success_notification_service.dart';

class MenuItemPageCursor {
  const MenuItemPageCursor({
    required this.name,
    required this.id,
  });

  final String name;
  final String id;

  factory MenuItemPageCursor.fromJson(Map<String, dynamic> json) {
    return MenuItemPageCursor(
      name: json['name']?.toString() ?? '',
      id: json['id']?.toString() ?? '',
    );
  }

  Map<String, String> toJson() => {'name': name, 'id': id};
}

class MenuItemsPage {
  const MenuItemsPage({
    required this.items,
    required this.cursor,
    required this.hasMore,
  });

  final List<MenuItemModel> items;
  final MenuItemPageCursor? cursor;
  final bool hasMore;
}

class MenuService {
  MenuService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  // Change this value to adjust how many menu items each server request loads.
  static const int menuItemsPageSize = 16;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('menu_items');

  Future<MenuItemsPage> fetchMenuItemsPage({
    MenuItemPageCursor? cursor,
    MenuItemType? itemType,
  }) async {
    Query<Map<String, dynamic>> query = _col;
    if (itemType != null) {
      query = query.where('item_type', isEqualTo: itemType.name);
    }
    query = query
        .orderBy('name')
        .orderBy(FieldPath.documentId)
        .limit(menuItemsPageSize);
    if (cursor != null) {
      query = query.startAfter([cursor.name, cursor.id]);
    }

    final snapshot = await query.get();
    final items = snapshot.docs.map(MenuItemModel.fromFirestore).toList();
    final lastItem = items.isEmpty ? null : items.last;
    return MenuItemsPage(
      items: items,
      cursor: lastItem == null
          ? cursor
          : MenuItemPageCursor(name: lastItem.name, id: lastItem.id),
      hasMore: items.length == menuItemsPageSize,
    );
  }

  Future<({int total, int available})> fetchMenuItemCounts({
    MenuItemType? itemType,
  }) async {
    Query<Map<String, dynamic>> totalQuery = _col;
    Query<Map<String, dynamic>> availableQuery = _col;
    if (itemType != null) {
      totalQuery = totalQuery.where('item_type', isEqualTo: itemType.name);
      availableQuery =
          availableQuery.where('item_type', isEqualTo: itemType.name);
    }
    final counts = await Future.wait([
      totalQuery.count().get(),
      availableQuery.where('is_available', isEqualTo: true).count().get(),
    ]);
    return (
      total: counts[0].count ?? 0,
      available: counts[1].count ?? 0,
    );
  }

  Future<List<MenuItemModel>> fetchMenuItems() async {
    final snapshot = await _col.get();
    final items = snapshot.docs.map(MenuItemModel.fromFirestore).toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    return items;
  }

  Stream<List<MenuItemModel>> streamMenuItems() {
    return _col.snapshots().map((snapshot) {
      final items = snapshot.docs.map(MenuItemModel.fromFirestore).toList()
        ..sort((a, b) => a.name.compareTo(b.name));
      return items;
    });
  }

  Future<MenuItemModel> fetchItemById(String id) async {
    if (id.trim().isEmpty) {
      throw ArgumentError('Menu item ID cannot be empty.');
    }

    final doc = await _col.doc(id).get();

    if (!doc.exists) {
      throw Exception('Menu item not found.');
    }

    return MenuItemModel.fromFirestore(doc);
  }

  /// Creates a new menu item.
  ///
  /// Uses the item name as the document ID so the collection shows
  /// readable names instead of random auto-generated IDs.
  Future<String> createItem(
    MenuItemModel item, {
    bool useGeneratedId = false,
  }) async {
    final doc = useGeneratedId ? _col.doc() : _col.doc(item.name.trim());
    final docId = doc.id;
    final data = item.toFirestore();

    data['created_at'] = FieldValue.serverTimestamp();
    data['updated_at'] = FieldValue.serverTimestamp();

    await doc.set(data);

    AdminSuccessNotificationService.show('Menu item created successfully.');
    return docId;
  }

  /// Updates an existing menu item.
  ///
  /// created_at is intentionally NOT touched.
  Future<void> updateItem(MenuItemModel item) async {
    if (item.id.trim().isEmpty) {
      throw ArgumentError(
        'Cannot update a menu item without an ID.',
      );
    }

    final data = item.toFirestore();

    data['updated_at'] = FieldValue.serverTimestamp();
    if (item.sizes.isNotEmpty) {
      data['price'] = FieldValue.delete();
    }

    await _col.doc(item.id).update(data);
    AdminSuccessNotificationService.show('Menu item updated successfully.');
  }

  /// Creates or updates depending on whether the item has an ID.
  Future<String?> saveItem(
    MenuItemModel item, {
    bool createNew = false,
  }) async {
    if (createNew) {
      return createItem(item, useGeneratedId: true);
    }
    if (item.id.trim().isEmpty) {
      return createItem(item);
    }

    await updateItem(item);

    return item.id;
  }

  Future<void> deleteItem(String id) async {
    if (id.trim().isEmpty) {
      throw ArgumentError(
        'Cannot delete a menu item without an ID.',
      );
    }

    await _col.doc(id).delete();
    AdminSuccessNotificationService.show('Menu item deleted successfully.');
  }

  Future<void> toggleAvailability(
    String id,
    bool available,
  ) async {
    if (id.trim().isEmpty) {
      throw ArgumentError(
        'Cannot change availability without an ID.',
      );
    }

    await _col.doc(id).update({
      'is_available': available,
      'available': available,
      'updated_at': FieldValue.serverTimestamp(),
    });
    AdminSuccessNotificationService.show('Menu item availability updated.');
  }

  Future<void> updateDisplaySettings({
    required String id,
    required bool showOnMobileApp,
    required bool featuredItem,
  }) async {
    if (id.trim().isEmpty) {
      throw ArgumentError(
        'Cannot update display settings without an ID.',
      );
    }

    await _col.doc(id).update({
      'show_on_mobile_app': showOnMobileApp,
      'featured_item': featuredItem,
      'updated_at': FieldValue.serverTimestamp(),
    });
    AdminSuccessNotificationService.show('Menu item display settings updated.');
  }
}
