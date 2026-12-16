import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/cache/cache_keys.dart';
import '../core/cache/cache_service.dart';
import '../models/category_model.dart';

class CategoryService {
  CategoryService({FirebaseFirestore? firestore, CacheService? cache})
      : _db = firestore ?? FirebaseFirestore.instance,
        _cache = cache ?? CacheService.instance;

  static const maxSubcategories = 5;

  final FirebaseFirestore _db;
  final CacheService _cache;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('menu_categories');

  Future<List<CategoryModel>> fetchCategories(
      {bool forceRefresh = false}) async {
    if (forceRefresh) await _cache.remove(CacheKeys.categories);

    return _cache.getOrFetch<List<CategoryModel>>(
      key: CacheKeys.categories,
      ttl: CacheTtl.categories,
      fetch: () async {
        final snapshot = await _col.orderBy('name').get();
        return snapshot.docs.map(CategoryModel.fromFirestore).toList();
      },
      encode: (list) => list
          .map((c) => {
                'id': c.id,
                ...c.toFirestore(),
              })
          .toList(),
      decode: (payload) {
        final raw = payload as List<dynamic>? ?? const [];
        return raw.whereType<Map>().map((m) {
          return CategoryModel.fromMap(Map<String, dynamic>.from(m));
        }).toList();
      },
    );
  }

  Stream<List<CategoryModel>> streamCategories() {
    final hasCachedSnapshot = _cache.getPayload(CacheKeys.categories) != null;
    return _cache.watch<List<CategoryModel>>(
      key: CacheKeys.categories,
      source: _col
          .orderBy('name')
          .snapshots(includeMetadataChanges: true)
          .where((snapshot) =>
              !hasCachedSnapshot || !snapshot.metadata.isFromCache)
          .map(
            (snapshot) =>
                snapshot.docs.map(CategoryModel.fromFirestore).toList(),
          ),
      encode: (list) =>
          list.map((c) => {'id': c.id, ...c.toFirestore()}).toList(),
      decode: (payload) {
        final raw = payload as List<dynamic>? ?? const [];
        return raw.whereType<Map>().map((m) {
          return CategoryModel.fromMap(Map<String, dynamic>.from(m));
        }).toList();
      },
    );
  }

  Future<CategoryModel> fetchCategoryById(String id) async {
    if (id.trim().isEmpty) {
      throw ArgumentError('Category ID cannot be empty.');
    }
    final doc = await _col.doc(id).get();
    if (!doc.exists) {
      throw Exception('Category not found.');
    }
    return CategoryModel.fromFirestore(doc);
  }
}
