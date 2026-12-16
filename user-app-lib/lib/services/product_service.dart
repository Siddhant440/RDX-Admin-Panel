import 'dart:convert';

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
    if (page < 0 || pageSize < 1) {
      throw ArgumentError('Page must be non-negative and page size positive.');
    }
    final key = CacheKeys.productsPage(page);
    if (forceRefresh) {
      if (page == 0) {
        await _cache.removeWhere(
          (cacheKey) => cacheKey.startsWith(CacheKeys.productsPagePrefix),
        );
      } else {
        await _cache.remove(key);
      }
    }

    // Prefer fresh page cache.
    if (_cache.isFresh(key, CacheTtl.products)) {
      final cached = _decodePage(key, page, pageSize);
      if (cached != null) return cached;
    }

    try {
      Query<Map<String, dynamic>> query = _col
          .orderBy('sort_order')
          .orderBy(FieldPath.documentId)
          .limit(pageSize + 1);
      var usesOffsetFallback = false;

      if (page > 0) {
        final previousKey = CacheKeys.productsPage(page - 1);
        final previousPayload = _cache.getPayload(previousKey);
        final cursorOrder =
            previousPayload is Map ? previousPayload['lastSortOrder'] : null;
        final cursorId =
            previousPayload is Map ? previousPayload['lastId'] : null;
        if (cursorOrder is num && cursorId is String && cursorId.isNotEmpty) {
          query = query.startAfter([cursorOrder, cursorId]);
        } else {
          // A direct page request without its preceding cursor is uncommon;
          // walk to the requested offset rather than returning a wrong page.
          usesOffsetFallback = true;
          query = _col
              .orderBy('sort_order')
              .orderBy(FieldPath.documentId)
              .limit(pageSize * (page + 1) + 1);
        }
      }

      final snapshot = await query.get();
      var docs = snapshot.docs;
      if (usesOffsetFallback) {
        docs = docs.skip(page * pageSize).take(pageSize).toList();
      } else {
        docs = docs.take(pageSize).toList();
      }

      final items = docs
          .map(MenuItemModel.fromFirestore)
          .where((p) => p.isAvailable)
          .toList();

      final hasMore = usesOffsetFallback
          ? snapshot.docs.length > (page + 1) * pageSize
          : snapshot.docs.length > pageSize;
      final lastDoc = docs.isEmpty ? null : docs.last;

      await _cache.put(key, {
        'items': _encodeProducts(items),
        'hasMore': hasMore,
        'pageSize': pageSize,
        if (lastDoc != null) ...{
          'lastSortOrder': lastDoc.data()['sort_order'] is num
              ? lastDoc.data()['sort_order'] as num
              : 0,
          'lastId': lastDoc.id,
        },
      });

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

  /// Fetches one page of products in the order returned by the menu filter.
  ///
  /// Only the requested page of document IDs is loaded from Firestore; the
  /// full filtered ID list is small metadata and is supplied by the filter
  /// callable already used by the menu.
  Future<PaginatedResult<MenuItemModel>> fetchFilteredProductsPage({
    required List<String> itemIds,
    required String filterType,
    required String? filterValue,
    required String sortOrder,
    int page = 0,
    int pageSize = defaultPageSize,
    bool forceRefresh = false,
  }) async {
    if (page < 0 || pageSize < 1) {
      throw ArgumentError('Page must be non-negative and page size positive.');
    }
    final filterKey = CacheKeys.menuFilterResults(
      filterType,
      filterValue?.trim().toLowerCase(),
      sortOrder,
    );
    final key = '${filterKey}_products_page_$page';
    if (forceRefresh) {
      if (page == 0) {
        await _cache.removeWhere(
          (cacheKey) => cacheKey.startsWith('${filterKey}_products_page_'),
        );
      } else {
        await _cache.remove(key);
      }
    }

    if (_cache.isFresh(key, CacheTtl.products)) {
      final cached = _decodePage(key, page, pageSize);
      if (cached != null) return cached;
    }

    final start = page * pageSize;
    final pageIds = itemIds.skip(start).take(pageSize).toList();
    if (pageIds.isEmpty) {
      return PaginatedResult(
        items: const [],
        page: page,
        pageSize: pageSize,
        hasMore: false,
      );
    }

    try {
      final snapshots = await Future.wait(
        <Future<QuerySnapshot<Map<String, dynamic>>>>[
          for (var offset = 0; offset < pageIds.length; offset += 10)
            _col
                .where(
                  FieldPath.documentId,
                  whereIn: pageIds.skip(offset).take(10).toList(),
                )
                .get(),
        ],
      );
      final productsById = <String, MenuItemModel>{};
      for (final snapshot in snapshots) {
        for (final doc in snapshot.docs) {
          final product = MenuItemModel.fromFirestore(doc);
          if (product.isAvailable) productsById[product.id] = product;
        }
      }

      final items = pageIds
          .map((id) => productsById[id])
          .whereType<MenuItemModel>()
          .toList();
      final hasMore = start + pageIds.length < itemIds.length;
      final result = PaginatedResult<MenuItemModel>(
        items: items,
        page: page,
        pageSize: pageSize,
        hasMore: hasMore,
      );
      await _cache.put(key, {
        'items': _encodeProducts(items),
        'hasMore': hasMore,
        'pageSize': pageSize,
      });
      return result;
    } catch (_) {
      final cached = _decodePage(key, page, pageSize);
      if (cached != null) return cached;
      rethrow;
    }
  }

  PaginatedResult<MenuItemModel>? _decodePage(
    String key,
    int page,
    int pageSize,
  ) {
    final payload = _cache.getPayload(key);
    if (payload is! Map || payload['pageSize'] != pageSize) return null;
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
      }).asyncMap((list) async {
        final encoded = _encodeProducts(list);
        final cached = _cache.getPayload(CacheKeys.products);
        if (jsonEncode(cached) != jsonEncode(encoded)) {
          await _invalidateDerivedProductCaches();
        }
        return list;
      }),
      encode: _encodeProducts,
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

  List<Map<String, dynamic>> _encodeProducts(List<MenuItemModel> products) =>
      products.map((product) => product.toJson()..['id'] = product.id).toList();

  Future<void> _invalidateDerivedProductCaches() {
    return _cache.removeWhere(
      (key) =>
          key.startsWith(CacheKeys.productsPagePrefix) ||
          key.startsWith(CacheKeys.menuFilterResultsPrefix),
    );
  }
}
