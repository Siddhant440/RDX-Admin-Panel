import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../core/cache/cache_keys.dart';
import '../core/cache/cache_service.dart';
import '../core/cache/paginated_result.dart';
import '../models/menu_item_model.dart';

/// Reads menu from Firestore `menu_items` with Hive offline cache + pagination.
class ProductService {
  ProductService({
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
    CacheService? cache,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _functions =
            functions ?? FirebaseFunctions.instanceFor(region: 'us-central1'),
        _cache = cache ?? CacheService.instance;

  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;
  final CacheService _cache;

  static const String collectionName = 'menu_items';
  static const int defaultPageSize = 20;

  CollectionReference<Map<String, dynamic>> get _col =>
      _firestore.collection(collectionName);

  // ---------------------------------------------------------------------------
  // Full list (cache-aside) — used by Home / filters that need everything
  // ---------------------------------------------------------------------------

  Future<List<MenuItemModel>> fetchProducts({bool forceRefresh = false}) async {
    if (forceRefresh) {
      await _cache.remove(CacheKeys.products);
    }

    return _cache.getOrFetch<List<MenuItemModel>>(
      key: CacheKeys.products,
      ttl: CacheTtl.products,
      fetch: _fetchAllFromNetwork,
      encode: (list) => list.map((p) => p.toJson()..['id'] = p.id).toList(),
      decode: (payload) {
        final raw = payload as List<dynamic>? ?? const [];
        return raw
            .whereType<Map>()
            .map((m) => MenuItemModel.fromJson(Map<String, dynamic>.from(m)))
            .where((p) => p.isAvailable)
            .toList();
      },
    );
  }

  Future<List<MenuItemModel>> _fetchAllFromNetwork() async {
    try {
      final snapshot = await _col.orderBy('sort_order').get();
      return snapshot.docs
          .map(MenuItemModel.fromFirestore)
          .where((p) => p.isAvailable)
          .toList();
    } on FirebaseException catch (e) {
      if (e.code == 'failed-precondition' || e.code == 'invalid-argument') {
        final snapshot = await _col.get();
        final list = snapshot.docs
            .map(MenuItemModel.fromFirestore)
            .where((p) => p.isAvailable)
            .toList();
        list.sort((a, b) {
          final byOrder = a.sortOrder.compareTo(b.sortOrder);
          if (byOrder != 0) return byOrder;
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
        return list;
      }
      rethrow;
    }
  }

  // ---------------------------------------------------------------------------
  // Pagination — limited page size, each page cached under its own key
  // ---------------------------------------------------------------------------

  /// Fetches one page of products. [page] is 0-based.
  ///
  /// Offline: serves the cached page when the network is unavailable.
  Future<PaginatedResult<MenuItemModel>> fetchProductsPage({
    int page = 0,
    int pageSize = defaultPageSize,
    bool forceRefresh = false,
  }) async {
    final key = CacheKeys.productsPage(page);
    if (forceRefresh) {
      await _cache.remove(key);
    }

    // Prefer fresh page cache.
    if (_cache.isFresh(key, CacheTtl.products)) {
      final cached = _decodePage(key, page, pageSize);
      if (cached != null) return cached;
    }

    try {
      Query<Map<String, dynamic>> query =
          _col.orderBy('sort_order').limit(pageSize);

      // Cursor: use last doc of previous page from cache or a lightweight probe.
      if (page > 0) {
        final previous = await _lastDocForPage(page - 1, pageSize);
        if (previous != null) {
          query = query.startAfterDocument(previous);
        } else {
          // Fallback offset-style (less efficient, works offline-cache gaps).
          query = _col.orderBy('sort_order').limit(pageSize * (page + 1));
        }
      }

      final snapshot = await query.get();
      var docs = snapshot.docs;
      if (page > 0 && docs.length > pageSize) {
        // Offset fallback: take the trailing page window.
        docs = docs.skip(page * pageSize).take(pageSize).toList();
      }

      final items = docs
          .map(MenuItemModel.fromFirestore)
          .where((p) => p.isAvailable)
          .toList();

      final hasMore = snapshot.docs.length >= pageSize;

      await _cache.put(key, {
        'items': items.map((p) => p.toJson()..['id'] = p.id).toList(),
        'hasMore': hasMore,
        'pageSize': pageSize,
      });

      // Keep a merged "all products so far" cache for screens that still
      // read the full list offline.
      await _mergeIntoAllCache(items);

      return PaginatedResult(
        items: items,
        page: page,
        pageSize: pageSize,
        hasMore: hasMore,
        isFromCache: false,
      );
    } catch (_) {
      final cached = _decodePage(key, page, pageSize);
      if (cached != null) return cached;

      // Last resort: slice from the full list cache.
      final all = _cache.getPayload(CacheKeys.products);
      if (all is List) {
        final list = all
            .whereType<Map>()
            .map((m) => MenuItemModel.fromJson(Map<String, dynamic>.from(m)))
            .where((p) => p.isAvailable)
            .toList();
        final start = page * pageSize;
        if (start < list.length) {
          final slice = list.skip(start).take(pageSize).toList();
          return PaginatedResult(
            items: slice,
            page: page,
            pageSize: pageSize,
            hasMore: start + pageSize < list.length,
            isFromCache: true,
          );
        }
      }
      rethrow;
    }
  }

  PaginatedResult<MenuItemModel>? _decodePage(
    String key,
    int page,
    int pageSize,
  ) {
    final payload = _cache.getPayload(key);
    if (payload is! Map) return null;
    final rawItems = payload['items'] as List<dynamic>? ?? const [];
    final items = rawItems
        .whereType<Map>()
        .map((m) => MenuItemModel.fromJson(Map<String, dynamic>.from(m)))
        .toList();
    return PaginatedResult(
      items: items,
      page: page,
      pageSize: pageSize,
      hasMore: payload['hasMore'] == true,
      isFromCache: true,
    );
  }

  Future<DocumentSnapshot<Map<String, dynamic>>?> _lastDocForPage(
    int page,
    int pageSize,
  ) async {
    try {
      final snapshot =
          await _col.orderBy('sort_order').limit(pageSize * (page + 1)).get();
      if (snapshot.docs.isEmpty) return null;
      final index = ((page + 1) * pageSize) - 1;
      if (index >= snapshot.docs.length) return snapshot.docs.last;
      return snapshot.docs[index];
    } catch (_) {
      return null;
    }
  }

  Future<void> _mergeIntoAllCache(List<MenuItemModel> pageItems) async {
    try {
      final existing = _cache.getPayload(CacheKeys.products);
      final byId = <String, Map<String, dynamic>>{};
      if (existing is List) {
        for (final item in existing.whereType<Map>()) {
          final map = Map<String, dynamic>.from(item);
          final id = map['id']?.toString() ?? '';
          if (id.isNotEmpty) byId[id] = map;
        }
      }
      for (final p in pageItems) {
        byId[p.id] = p.toJson()..['id'] = p.id;
      }
      await _cache.put(CacheKeys.products, byId.values.toList());
    } catch (_) {}
  }

  Future<List<MenuItemModel>> fetchPopularProducts() async {
    final products = await fetchProducts();
    return products.where((product) {
      return product.tags.any((tag) {
        final normalizedTag = tag.trim().toLowerCase();
        return normalizedTag == 'bestseller' || normalizedTag == 'popular';
      });
    }).toList();
  }

  Future<List<String>> filterMenuItemIds({
    required String filterType,
    required String? filterValue,
    required String sortOrder,
  }) {
    const filterTypes = {'category', 'regionality', 'tag', 'preparation'};
    const sortOrders = {'none', 'priceLowToHigh', 'priceHighToLow'};
    final normalizedValue = filterValue?.trim() ?? '';

    if (!filterTypes.contains(filterType) ||
        !sortOrders.contains(sortOrder) ||
        normalizedValue.length > 100) {
      throw ArgumentError('Invalid menu filter selection.');
    }

    final cacheKey = CacheKeys.menuFilterResults(
      filterType,
      normalizedValue.isEmpty ? null : normalizedValue.toLowerCase(),
      sortOrder,
    );

    return _cache.getOrFetch<List<String>>(
      key: cacheKey,
      ttl: CacheTtl.menuFilterResults,
      fetch: () async {
        final result = await _functions
            .httpsCallable('filterMenuItems')
            .call<Map<dynamic, dynamic>>({
          'filter_type': filterType,
          'filter_value': normalizedValue.isEmpty ? null : normalizedValue,
          'sort_order': sortOrder,
        });
        final rawItems = result.data['items'];
        if (rawItems is! List ||
            rawItems.any(
              (item) => item is! String || item.trim().isEmpty,
            ) ||
            rawItems.toSet().length != rawItems.length) {
          throw const FormatException(
            'The menu filter response has an invalid items list.',
          );
        }
        return rawItems.cast<String>();
      },
      encode: (ids) => ids,
      decode: (payload) {
        if (payload is! List ||
            payload.any(
              (item) => item is! String || item.trim().isEmpty,
            ) ||
            payload.toSet().length != payload.length) {
          throw const FormatException(
            'The cached menu filter response is invalid.',
          );
        }
        return payload.cast<String>();
      },
    );
  }

  Future<List<MenuItemModel>> fetchTopSellingProducts() async {
    final result = await _functions
        .httpsCallable('getTopSellingProducts')
        .call<Map<dynamic, dynamic>>();
    final rankedNames = result.data['items'];
    if (rankedNames is! List || rankedNames.any((item) => item is! String)) {
      throw const FormatException(
        'The top-selling products response has an invalid items list.',
      );
    }

    final names = rankedNames
        .cast<String>()
        .map((name) => name.trim())
        .where((name) => name.isNotEmpty)
        .take(5)
        .toList();
    if (names.isEmpty) return const [];

    final products = await fetchProducts();
    final productsByName = <String, MenuItemModel>{};
    for (final product in products) {
      productsByName.putIfAbsent(
        product.name.trim().toLowerCase(),
        () => product,
      );
    }

    return names
        .map((name) => productsByName[name.toLowerCase()])
        .whereType<MenuItemModel>()
        .toList();
  }

  Stream<List<MenuItemModel>> watchProducts() {
    final hasCachedSnapshot = _cache.getPayload(CacheKeys.products) != null;
    return _cache.watch<List<MenuItemModel>>(
      key: CacheKeys.products,
      source: _col
          .snapshots(includeMetadataChanges: true)
          .where((snapshot) =>
              !hasCachedSnapshot || !snapshot.metadata.isFromCache)
          .map((snapshot) {
        final list = snapshot.docs
            .map(MenuItemModel.fromFirestore)
            .where((p) => p.isAvailable)
            .toList();
        list.sort((a, b) {
          final byOrder = a.sortOrder.compareTo(b.sortOrder);
          if (byOrder != 0) return byOrder;
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
        return list;
      }),
      encode: (list) => list.map((p) => p.toJson()..['id'] = p.id).toList(),
      decode: (payload) {
        final raw = payload as List<dynamic>? ?? const [];
        return raw
            .whereType<Map>()
            .map((m) => MenuItemModel.fromJson(Map<String, dynamic>.from(m)))
            .where((p) => p.isAvailable)
            .toList();
      },
    );
  }
}
