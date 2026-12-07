import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/cache/cache_keys.dart';
import '../core/cache/cache_service.dart';
import '../models/tag_model.dart';

class TagService {
  TagService({FirebaseFirestore? firestore, CacheService? cache})
      : _db = firestore ?? FirebaseFirestore.instance,
        _cache = cache ?? CacheService.instance;

  final FirebaseFirestore _db;
  final CacheService _cache;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('menu_tags');

  Future<List<TagModel>> fetchTags({bool forceRefresh = false}) async {
    if (forceRefresh) await _cache.remove(CacheKeys.tags);

    return _cache.getOrFetch<List<TagModel>>(
      key: CacheKeys.tags,
      ttl: CacheTtl.filters,
      fetch: () async {
        final snapshot = await _col.orderBy('name').get();
        return snapshot.docs.map(TagModel.fromFirestore).toList();
      },
      encode: (list) => list.map((t) => {'id': t.id, 'name': t.name}).toList(),
      decode: (payload) {
        final raw = payload as List<dynamic>? ?? const [];
        return raw.whereType<Map>().map((m) {
          final map = Map<String, dynamic>.from(m);
          return TagModel(
            id: map['id']?.toString() ?? '',
            name: map['name']?.toString() ?? '',
          );
        }).toList();
      },
    );
  }

  Stream<List<TagModel>> streamTags() {
    final hasCachedSnapshot = _cache.getPayload(CacheKeys.tags) != null;
    return _cache.watch<List<TagModel>>(
      key: CacheKeys.tags,
      source: _col
          .orderBy('name')
          .snapshots(includeMetadataChanges: true)
          .where((snapshot) =>
              !hasCachedSnapshot || !snapshot.metadata.isFromCache)
          .map(
            (snapshot) => snapshot.docs.map(TagModel.fromFirestore).toList(),
          ),
      encode: (list) => list.map((t) => {'id': t.id, 'name': t.name}).toList(),
      decode: (payload) {
        final raw = payload as List<dynamic>? ?? const [];
        return raw.whereType<Map>().map((m) {
          final map = Map<String, dynamic>.from(m);
          return TagModel(
            id: map['id']?.toString() ?? '',
            name: map['name']?.toString() ?? '',
          );
        }).toList();
      },
    );
  }
}
