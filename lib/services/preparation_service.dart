import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/category_page.dart';
import '../models/preparation_model.dart';
import 'admin_success_notification_service.dart';

/// Handles reading and writing preparation styles to Firestore.
///
/// Like [RegionalityService], creating a preparation from the menu item
/// form is deferred — the "+ Add preparation" dialog on the form does NOT
/// call [createPreparation] itself. A newly typed preparation is only
/// persisted once the surrounding menu item form is actually submitted.
/// [updatePreparation]/[deletePreparation] are used by the manage-category
/// screen, where edits/deletes are immediate.
class PreparationService {
  PreparationService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  static const int preparationPageSize = 10;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('menu_preparations');

  Future<List<PreparationModel>> fetchPreparations() async {
    final snapshot = await _col.get();
    final preparations = snapshot.docs
        .map(PreparationModel.fromFirestore)
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    return preparations;
  }

  Stream<List<PreparationModel>> streamPreparations() {
    return _col.snapshots().map((snapshot) {
      final preparations = snapshot.docs
          .map(PreparationModel.fromFirestore)
          .toList()
        ..sort((a, b) => a.name.compareTo(b.name));
      return preparations;
    });
  }

  Query<Map<String, dynamic>> _pageQuery() => _col
      .orderBy('name')
      .orderBy(FieldPath.documentId)
      .limit(preparationPageSize);

  Stream<MenuManagePage<PreparationModel>> streamPreparationPage() {
    return _pageQuery().snapshots().map((snapshot) {
      final items = snapshot.docs.map(PreparationModel.fromFirestore).toList();
      final last = items.isEmpty ? null : items.last;
      return MenuManagePage(
        items: items,
        cursor: last == null
            ? null
            : MenuManagePageCursor(name: last.name, id: last.id),
        hasMore: items.length == preparationPageSize,
      );
    });
  }

  Future<MenuManagePage<PreparationModel>> fetchPreparationPage({
    MenuManagePageCursor? cursor,
  }) async {
    var query = _pageQuery();
    if (cursor != null) {
      query = query.startAfter([cursor.name, cursor.id]);
    }
    final snapshot = await query.get();
    final items = snapshot.docs.map(PreparationModel.fromFirestore).toList();
    final last = items.isEmpty ? null : items.last;
    return MenuManagePage(
      items: items,
      cursor: last == null
          ? cursor
          : MenuManagePageCursor(name: last.name, id: last.id),
      hasMore: items.length == preparationPageSize,
    );
  }

  Future<PreparationModel> createPreparation({required String name}) async {
    final trimmedName = name.trim();

    if (trimmedName.isEmpty) {
      throw ArgumentError('Preparation name cannot be empty.');
    }

    final slug = await _uniqueSlug(_slugify(trimmedName));

    await _col.doc(slug).set({
      'name': trimmedName,
      'created_at': FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    });

    AdminSuccessNotificationService.show('Preparation created successfully.');
    return PreparationModel(id: slug, name: trimmedName);
  }

  Future<void> updatePreparation(PreparationModel preparation) async {
    if (preparation.id.trim().isEmpty) {
      throw ArgumentError('Cannot update a preparation without an ID.');
    }

    await _col.doc(preparation.id).update({
      'name': preparation.name,
      'updated_at': FieldValue.serverTimestamp(),
    });
    AdminSuccessNotificationService.show('Preparation updated successfully.');
  }

  Future<void> deletePreparation(String id) async {
    if (id.trim().isEmpty) {
      throw ArgumentError('Cannot delete a preparation without an ID.');
    }

    await _col.doc(id).delete();
    AdminSuccessNotificationService.show('Preparation deleted successfully.');
  }

  String _slugify(String value) {
    final slug = value
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r"[^a-z0-9\s-]"), '')
        .replaceAll(RegExp(r'\s+'), '-')
        .replaceAll(RegExp(r'-+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');

    return slug.isEmpty ? 'preparation' : slug;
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
