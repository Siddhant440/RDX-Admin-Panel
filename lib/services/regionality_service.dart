import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/category_page.dart';
import '../models/regionality_model.dart';
import 'admin_success_notification_service.dart';

/// Handles reading and writing regionalities to Firestore.
///
/// Creating a regionality is explicit. The "+ Add regionality" dialog on
/// the menu item form saves the new option immediately so it can be reused
/// by other items.
///
/// [updateRegionality]/[deleteRegionality] are used by the manage-category
/// screen, where edits/deletes are immediate — same contract as
/// [PreparationService].
class RegionalityService {
  RegionalityService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  static const int regionalityPageSize = 10;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('menu_regionalities');

  Future<List<RegionalityModel>> fetchRegionalities() async {
    final snapshot = await _col.get();
    final regionalities = snapshot.docs
        .map(RegionalityModel.fromFirestore)
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    return regionalities;
  }

  Stream<List<RegionalityModel>> streamRegionalities() {
    return _col.snapshots().map((snapshot) {
      final regionalities = snapshot.docs
          .map(RegionalityModel.fromFirestore)
          .toList()
        ..sort((a, b) => a.name.compareTo(b.name));
      return regionalities;
    });
  }

  Query<Map<String, dynamic>> _pageQuery() => _col
      .orderBy('name')
      .orderBy(FieldPath.documentId)
      .limit(regionalityPageSize);

  Stream<MenuManagePage<RegionalityModel>> streamRegionalityPage() {
    return _pageQuery().snapshots().map((snapshot) {
      final items = snapshot.docs.map(RegionalityModel.fromFirestore).toList();
      final last = items.isEmpty ? null : items.last;
      return MenuManagePage(
        items: items,
        cursor: last == null
            ? null
            : MenuManagePageCursor(name: last.name, id: last.id),
        hasMore: items.length == regionalityPageSize,
      );
    });
  }

  Future<MenuManagePage<RegionalityModel>> fetchRegionalityPage({
    MenuManagePageCursor? cursor,
  }) async {
    var query = _pageQuery();
    if (cursor != null) {
      query = query.startAfter([cursor.name, cursor.id]);
    }
    final snapshot = await query.get();
    final items = snapshot.docs.map(RegionalityModel.fromFirestore).toList();
    final last = items.isEmpty ? null : items.last;
    return MenuManagePage(
      items: items,
      cursor: last == null
          ? cursor
          : MenuManagePageCursor(name: last.name, id: last.id),
      hasMore: items.length == regionalityPageSize,
    );
  }

  /// Creates a regionality with a readable slug ID derived from the name
  /// (e.g. "Punjabi" -> "punjabi"), with a numeric suffix appended on
  /// collision — matching [CategoryService]'s ID scheme.
  Future<RegionalityModel> createRegionality({required String name}) async {
    final trimmedName = name.trim();

    if (trimmedName.isEmpty) {
      throw ArgumentError('Regionality name cannot be empty.');
    }

    final slug = await _uniqueSlug(_slugify(trimmedName));

    await _col.doc(slug).set({
      'name': trimmedName,
      'created_at': FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    });

    AdminSuccessNotificationService.show('Regionality created successfully.');
    return RegionalityModel(id: slug, name: trimmedName);
  }

  /// Renames an existing regionality in place (keeps the same doc/slug
  /// ID). Used by the manage-category screen's immediate-edit flow.
  Future<void> updateRegionality(RegionalityModel regionality) async {
    if (regionality.id.trim().isEmpty) {
      throw ArgumentError('Cannot update a regionality without an ID.');
    }

    await _col.doc(regionality.id).update({
      'name': regionality.name,
      'updated_at': FieldValue.serverTimestamp(),
    });
    await _rewriteRegionalityReferences(regionality);
    AdminSuccessNotificationService.show('Regionality updated successfully.');
  }

  Future<void> _rewriteRegionalityReferences(
    RegionalityModel regionality,
  ) async {
    final snapshot = await _db
        .collection('menu_items')
        .where('regionality_id', isEqualTo: regionality.id)
        .get();
    for (var start = 0; start < snapshot.docs.length; start += 450) {
      final batch = _db.batch();
      for (final document
          in snapshot.docs.skip(start).take(450).toList(growable: false)) {
        batch.update(document.reference, {
          'regionality': regionality.name,
          'updated_at': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    }
  }

  Future<void> deleteRegionality(String id) async {
    if (id.trim().isEmpty) {
      throw ArgumentError('Cannot delete a regionality without an ID.');
    }

    await _col.doc(id).delete();
    AdminSuccessNotificationService.show('Regionality deleted successfully.');
  }

  String _slugify(String value) {
    final slug = value
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r"[^a-z0-9\s-]"), '')
        .replaceAll(RegExp(r'\s+'), '-')
        .replaceAll(RegExp(r'-+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');

    return slug.isEmpty ? 'regionality' : slug;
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
