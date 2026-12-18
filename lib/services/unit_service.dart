import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/inventory_page.dart';
import '../models/unit_model.dart';
import 'admin_success_notification_service.dart';

class UnitService {
  UnitService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  // Change this value to adjust how many units each request loads.
  static const int unitPageSize = 10;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('inventory_units');

  Future<List<UnitModel>> fetchUnits() async {
    final snapshot = await _col.get();
    final units = snapshot.docs.map(UnitModel.fromFirestore).toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    return units;
  }

  Future<InventoryPage<UnitModel>> fetchUnitPage({
    InventoryPageCursor? cursor,
  }) async {
    Query<Map<String, dynamic>> query =
        _col.orderBy('name').orderBy(FieldPath.documentId).limit(unitPageSize);
    if (cursor != null) {
      query = query.startAfter([cursor.name, cursor.id]);
    }

    final snapshot = await query.get();
    final items = snapshot.docs.map(UnitModel.fromFirestore).toList();
    final lastItem = items.isEmpty ? null : items.last;
    return InventoryPage(
      items: items,
      cursor: lastItem == null
          ? cursor
          : InventoryPageCursor(name: lastItem.name, id: lastItem.id),
      hasMore: items.length == unitPageSize,
    );
  }

  Stream<List<UnitModel>> streamUnits() {
    return _col.snapshots().map((snapshot) {
      final units = snapshot.docs.map(UnitModel.fromFirestore).toList()
        ..sort((a, b) => a.name.compareTo(b.name));
      return units;
    });
  }

  Future<UnitModel> createUnit({required String name}) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Unit name cannot be empty.');
    }

    final slug = await _uniqueSlug(_slugify(trimmed));
    await _col.doc(slug).set({
      'name': trimmed,
      'created_at': FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    });

    AdminSuccessNotificationService.show(
      'Measurement unit created successfully.',
    );
    return UnitModel(id: slug, name: trimmed);
  }

  Future<void> updateUnit(UnitModel unit) async {
    if (unit.id.trim().isEmpty) {
      throw ArgumentError('Cannot update a unit without an ID.');
    }
    await _col.doc(unit.id).update({
      'name': unit.name,
      'updated_at': FieldValue.serverTimestamp(),
    });
    AdminSuccessNotificationService.show(
      'Measurement unit updated successfully.',
    );
  }

  Future<void> deleteUnit(String id) async {
    if (id.trim().isEmpty) {
      throw ArgumentError('Cannot delete a unit without an ID.');
    }
    await _col.doc(id).delete();
    AdminSuccessNotificationService.show(
      'Measurement unit deleted successfully.',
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
    return slug.isEmpty ? 'unit' : slug;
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
