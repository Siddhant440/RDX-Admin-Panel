import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/cache/cache_keys.dart';
import '../core/cache/cache_service.dart';
import '../models/preparation_model.dart';

class PreparationService {
  PreparationService({FirebaseFirestore? firestore, CacheService? cache})
      : _db = firestore ?? FirebaseFirestore.instance,
        _cache = cache ?? CacheService.instance;

  final FirebaseFirestore _db;
  final CacheService _cache;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('menu_preparations');

  Future<List<PreparationModel>> fetchPreparations(
      {bool forceRefresh = false}) async {
    if (forceRefresh) await _cache.remove(CacheKeys.preparations);

    return _cache.getOrFetch<List<PreparationModel>>(
      key: CacheKeys.preparations,
      ttl: CacheTtl.filters,
      fetch: () async {
        final snapshot = await _col.orderBy('name').get();
        return snapshot.docs.map(PreparationModel.fromFirestore).toList();
      },
      encode: (list) => list.map((p) => {'id': p.id, 'name': p.name}).toList(),
      decode: (payload) {
        final raw = payload as List<dynamic>? ?? const [];
        return raw.whereType<Map>().map((m) {
          final map = Map<String, dynamic>.from(m);
          return PreparationModel(
            id: map['id']?.toString() ?? '',
            name: map['name']?.toString() ?? '',
          );
        }).toList();
      },
    );
  }

  Stream<List<PreparationModel>> streamPreparations() {
    final hasCachedSnapshot = _cache.getPayload(CacheKeys.preparations) != null;
    return _cache.watch<List<PreparationModel>>(
      key: CacheKeys.preparations,
      source: _col
          .orderBy('name')
          .snapshots(includeMetadataChanges: true)
          .where((snapshot) =>
              !hasCachedSnapshot || !snapshot.metadata.isFromCache)
          .map(
            (snapshot) =>
                snapshot.docs.map(PreparationModel.fromFirestore).toList(),
          ),
      encode: (list) => list.map((p) => {'id': p.id, 'name': p.name}).toList(),
      decode: (payload) {
        final raw = payload as List<dynamic>? ?? const [];
        return raw.whereType<Map>().map((m) {
          final map = Map<String, dynamic>.from(m);
          return PreparationModel(
            id: map['id']?.toString() ?? '',
            name: map['name']?.toString() ?? '',
          );
        }).toList();
      },
    );
  }
}
