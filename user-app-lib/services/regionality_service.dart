import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/cache/cache_keys.dart';
import '../core/cache/cache_service.dart';
import '../models/regionality_model.dart';

class RegionalityService {
  RegionalityService({FirebaseFirestore? firestore, CacheService? cache})
      : _db = firestore ?? FirebaseFirestore.instance,
        _cache = cache ?? CacheService.instance;

  final FirebaseFirestore _db;
  final CacheService _cache;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('menu_regionalities');

  Future<List<RegionalityModel>> fetchRegionalities(
      {bool forceRefresh = false}) async {
    if (forceRefresh) await _cache.remove(CacheKeys.regionalities);

    return _cache.getOrFetch<List<RegionalityModel>>(
      key: CacheKeys.regionalities,
      ttl: CacheTtl.filters,
      fetch: () async {
        final snapshot = await _col.orderBy('name').get();
        return snapshot.docs.map(RegionalityModel.fromFirestore).toList();
      },
      encode: (list) => list.map((r) => {'id': r.id, 'name': r.name}).toList(),
      decode: (payload) {
        final raw = payload as List<dynamic>? ?? const [];
        return raw.whereType<Map>().map((m) {
          final map = Map<String, dynamic>.from(m);
          return RegionalityModel(
            id: map['id']?.toString() ?? '',
            name: map['name']?.toString() ?? '',
          );
        }).toList();
      },
    );
  }

  Stream<List<RegionalityModel>> streamRegionalities() {
    final hasCachedSnapshot =
        _cache.getPayload(CacheKeys.regionalities) != null;
    return _cache.watch<List<RegionalityModel>>(
      key: CacheKeys.regionalities,
      source: _col
          .orderBy('name')
          .snapshots(includeMetadataChanges: true)
          .where((snapshot) =>
              !hasCachedSnapshot || !snapshot.metadata.isFromCache)
          .map(
            (snapshot) =>
                snapshot.docs.map(RegionalityModel.fromFirestore).toList(),
          ),
      encode: (list) => list.map((r) => {'id': r.id, 'name': r.name}).toList(),
      decode: (payload) {
        final raw = payload as List<dynamic>? ?? const [];
        return raw.whereType<Map>().map((m) {
          final map = Map<String, dynamic>.from(m);
          return RegionalityModel(
            id: map['id']?.toString() ?? '',
            name: map['name']?.toString() ?? '',
          );
        }).toList();
      },
    );
  }
}
