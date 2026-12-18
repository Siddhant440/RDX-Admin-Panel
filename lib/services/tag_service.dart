import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/category_page.dart';
import '../models/tag_model.dart';
import 'admin_success_notification_service.dart';

/// Handles reading and writing custom tags to Firestore.
///
/// Unlike [PreparationService]/[RegionalityService], a custom tag is
/// persisted immediately when created — tags are managed as their own
/// pool (editable/deletable from the manage-category screen) independent
/// of any single menu item, the same way categories are.
class TagService {
  TagService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  /// Only 4 custom tags are allowed, on top of the 4 fixed built-in tags
  /// (Featured, Bestseller, New, Popular) that live in the UI only.
  static const maxCustomTags = 4;

  final FirebaseFirestore _db;

  static const int tagPageSize = 10;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('menu_tags');

  Future<List<TagModel>> fetchTags() async {
    final snapshot = await _col.get();
    final tags = snapshot.docs.map(TagModel.fromFirestore).toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    return tags;
  }

  Stream<List<TagModel>> streamTags() {
    return _col.snapshots().map((snapshot) {
      final tags = snapshot.docs.map(TagModel.fromFirestore).toList()
        ..sort((a, b) => a.name.compareTo(b.name));
      return tags;
    });
  }

  Query<Map<String, dynamic>> _pageQuery() =>
      _col.orderBy('name').orderBy(FieldPath.documentId).limit(tagPageSize);

  Stream<MenuManagePage<TagModel>> streamTagPage() {
    return _pageQuery().snapshots().map((snapshot) {
      final items = snapshot.docs.map(TagModel.fromFirestore).toList();
      final last = items.isEmpty ? null : items.last;
      return MenuManagePage(
        items: items,
        cursor: last == null
            ? null
            : MenuManagePageCursor(name: last.name, id: last.id),
        hasMore: items.length == tagPageSize,
      );
    });
  }

  Future<MenuManagePage<TagModel>> fetchTagPage({
    MenuManagePageCursor? cursor,
  }) async {
    var query = _pageQuery();
    if (cursor != null) {
      query = query.startAfter([cursor.name, cursor.id]);
    }
    final snapshot = await query.get();
    final items = snapshot.docs.map(TagModel.fromFirestore).toList();
    final last = items.isEmpty ? null : items.last;
    return MenuManagePage(
      items: items,
      cursor: last == null
          ? cursor
          : MenuManagePageCursor(name: last.name, id: last.id),
      hasMore: items.length == tagPageSize,
    );
  }

  Future<TagModel> createTag({required String name}) async {
    final trimmedName = name.trim();

    if (trimmedName.isEmpty) {
      throw ArgumentError('Tag name cannot be empty.');
    }

    final existing = await fetchTags();
    if (existing.length >= maxCustomTags) {
      throw StateError(
        'You can only create up to $maxCustomTags custom tags.',
      );
    }

    final slug = await _uniqueSlug(_slugify(trimmedName));

    await _col.doc(slug).set({
      'name': trimmedName,
      'created_at': FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    });

    AdminSuccessNotificationService.show('Tag created successfully.');
    return TagModel(id: slug, name: trimmedName);
  }

  Future<void> updateTag(TagModel tag) async {
    if (tag.id.trim().isEmpty) {
      throw ArgumentError('Cannot update a tag without an ID.');
    }

    final oldSnapshot = await _col.doc(tag.id).get();
    final oldName = oldSnapshot.data()?['name']?.toString() ?? '';
    final oldTagKey = _tagKey(oldName);
    final newTagKey = _tagKey(tag.name);

    await _col.doc(tag.id).update({
      'name': tag.name,
      'updated_at': FieldValue.serverTimestamp(),
    });
    await _rewriteTagReferences(
      oldTagKey: oldTagKey,
      newTagKey: newTagKey,
      oldName: oldName,
    );
    AdminSuccessNotificationService.show('Tag updated successfully.');
  }

  String _tagKey(String name) =>
      name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '_');

  Future<void> _rewriteTagReferences({
    required String oldTagKey,
    required String newTagKey,
    required String oldName,
  }) async {
    if (oldTagKey.isEmpty || oldTagKey == newTagKey) return;
    final snapshot = await _db.collection('menu_items').get();
    for (var start = 0; start < snapshot.docs.length; start += 450) {
      final batch = _db.batch();
      for (final document
          in snapshot.docs.skip(start).take(450).toList(growable: false)) {
        final data = document.data();
        final rawTags = data['tags'];
        if (rawTags is! List) continue;
        final tags = rawTags.map((tag) => tag.toString()).toList();
        var changed = false;
        for (var index = 0; index < tags.length; index++) {
          final normalized = tags[index].trim();
          if (normalized == oldTagKey ||
              _tagKey(normalized) == oldTagKey ||
              normalized.toLowerCase() == oldName.trim().toLowerCase()) {
            tags[index] = newTagKey;
            changed = true;
          }
        }
        if (!changed) continue;
        batch.update(document.reference, {
          'tags': tags.toSet().toList(),
          'updated_at': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    }
  }

  Future<void> deleteTag(String id) async {
    if (id.trim().isEmpty) {
      throw ArgumentError('Cannot delete a tag without an ID.');
    }

    await _col.doc(id).delete();
    AdminSuccessNotificationService.show('Tag deleted successfully.');
  }

  String _slugify(String value) {
    final slug = value
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r"[^a-z0-9\s-]"), '')
        .replaceAll(RegExp(r'\s+'), '-')
        .replaceAll(RegExp(r'-+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');

    return slug.isEmpty ? 'tag' : slug;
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
