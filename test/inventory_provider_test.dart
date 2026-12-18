import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/core/store/inventory_cache.dart';
import 'package:rdx_admin/models/inventory_item_model.dart';
import 'package:rdx_admin/providers/inventory_provider.dart';
import 'package:rdx_admin/services/inventory_service.dart';

void main() {
  group('InventoryProvider automatic refresh', () {
    late _FakeInventoryService service;
    late InventoryProvider provider;
    late _MemoryInventoryCache cache;

    setUp(() {
      service = _FakeInventoryService();
      cache = _MemoryInventoryCache();
      provider = InventoryProvider(service, cache: cache);
    });

    tearDown(() async {
      provider.dispose();
      await service.close();
    });

    test('refreshes changed items and preserves unchanged item instances',
        () async {
      service.response = _response(riceQuantity: 10);
      await provider.load();

      final originalRice =
          provider.items.firstWhere((item) => item.id == 'rice');
      final originalFlour =
          provider.items.firstWhere((item) => item.id == 'flour');
      final fetchCount = service.fetchCount;
      var notifications = 0;
      provider.addListener(() => notifications++);

      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(notifications, 0);

      service.response = _response(riceQuantity: 7);
      service.updateVersion();
      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(service.fetchCount, greaterThanOrEqualTo(fetchCount + 1));
      expect(notifications, greaterThan(0));
      expect(
        provider.items.firstWhere((item) => item.id == 'rice').quantity,
        7,
      );
      expect(
        identical(
          provider.items.firstWhere((item) => item.id == 'rice'),
          originalRice,
        ),
        isFalse,
      );
      expect(
        identical(
          provider.items.firstWhere((item) => item.id == 'flour'),
          originalFlour,
        ),
        isTrue,
      );
      expect(
        identical(
          provider.filteredItems.firstWhere((item) => item.id == 'flour'),
          originalFlour,
        ),
        isTrue,
      );
      expect(provider.isLoading, isFalse);
    });

    test('category changes fetch and display the filtered page', () async {
      await provider.load();
      final fetchCount = service.fetchCount;
      var notified = false;
      provider.addListener(() => notified = true);

      provider.setCategory('Baking');
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(notified, isTrue);
      expect(provider.selectedCategory, 'Baking');
      expect(provider.filteredItems.map((item) => item.id), ['sugar']);
      expect(service.fetchCount, greaterThan(fetchCount));
    });

    test('search and stock filters fetch matching items', () async {
      await provider.load();

      provider.setSearch('sug');
      await Future<void>.delayed(const Duration(milliseconds: 380));
      expect(provider.filteredItems.map((item) => item.id), ['sugar']);

      provider.setSearch('');
      await Future<void>.delayed(const Duration(milliseconds: 380));
      provider.setStockLevelFilter('Critical');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(provider.filteredItems.map((item) => item.id), ['sugar']);
    });

    test('loads ten items at a time and restores all loaded items offline',
        () async {
      service.response = _responseWithItemCount(20);

      await provider.load();

      expect(provider.pageSize, 10);
      expect(provider.items, hasLength(10));
      expect(service.pageRequests.first['limit'], 10);

      await provider.loadMore();

      expect(provider.items, hasLength(20));
      expect(service.pageRequests.last['cursor'], '10');
      expect(cache.snapshots['overall|All|All|']!['items'], hasLength(20));

      await provider.refresh();
      expect(provider.items, hasLength(20));
      expect(
        service.pageRequests.every((request) => request['limit'] == 10),
        isTrue,
      );

      cache.snapshots['overall|All|All|']!['saved_at'] =
          DateTime.now().subtract(const Duration(days: 1)).toIso8601String();
      final offlineService = _FakeInventoryService()..failRequests = true;
      final offlineProvider = InventoryProvider(
        offlineService,
        cache: cache,
      );

      await offlineProvider.load();

      expect(offlineProvider.items, hasLength(20));
      expect(offlineProvider.isOffline, isTrue);

      offlineProvider.dispose();
      await offlineService.close();
    });
  });
}

class _FakeInventoryService implements InventoryService {
  Map<String, dynamic> response = _response(riceQuantity: 10);
  int fetchCount = 0;
  int version = 1;
  bool failRequests = false;
  final List<Map<String, dynamic>> pageRequests = [];
  final StreamController<int> _versions = StreamController<int>.broadcast();

  void updateVersion() {
    version++;
    _versions.add(version);
  }

  Future<void> close() => _versions.close();

  @override
  Stream<int> watchVersion() => _versions.stream;

  @override
  Future<Map<String, dynamic>> fetchPage({
    required String period,
    required String search,
    required String category,
    required String stockLevel,
    required int limit,
    String? cursor,
  }) async {
    if (failRequests) throw StateError('offline');
    fetchCount++;
    pageRequests.add({'limit': limit, 'cursor': cursor});
    final allItems = List<Map<String, dynamic>>.from(
      (response['items'] as List).map(
        (item) => Map<String, dynamic>.from(item as Map),
      ),
    ).where((item) {
      final name = '${item['name']}'.toLowerCase();
      final itemCategory = '${item['category']}';
      final status = '${item['status']}'.toLowerCase();
      return (search.isEmpty || name.contains(search.toLowerCase())) &&
          (category == 'All' || itemCategory == category) &&
          (stockLevel == 'All' || status == stockLevel.toLowerCase());
    }).toList();
    final start = int.tryParse(cursor ?? '') ?? 0;
    final end =
        start + limit < allItems.length ? start + limit : allItems.length;
    return {
      'items': allItems.sublist(start, end),
      'next_cursor': end < allItems.length ? '$end' : null,
      'has_more': end < allItems.length,
      'total_matching': allItems.length,
      'version': version,
    };
  }

  @override
  Future<Map<String, dynamic>> fetchStats({required String period}) async {
    if (failRequests) throw StateError('offline');
    return {...response, 'version': version};
  }

  @override
  Future<Map<String, dynamic>> fetchInventoryData({
    required String period,
    required String search,
    required String category,
    required String stockLevel,
  }) async {
    fetchCount++;
    return response;
  }

  @override
  Future<InventoryStockHistoryPage> fetchStockHistory(
    String id, {
    String? cursor,
  }) =>
      throw UnimplementedError();

  @override
  Future<void> addStock(
    String id,
    double quantity, {
    required double purchaseCost,
  }) =>
      throw UnimplementedError();

  @override
  Future<void> useStock(String id, double quantity) =>
      throw UnimplementedError();

  @override
  Future<String> saveItem(InventoryItemModel item) =>
      throw UnimplementedError();

  @override
  Future<void> deleteItem(String id) => throw UnimplementedError();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Map<String, dynamic> _response({required double riceQuantity}) {
  final items = [
    {
      'id': 'rice',
      'name': 'Rice',
      'category': 'Dry Goods',
      'quantity': riceQuantity,
      'min_required': 5,
      'max_capacity': 20,
      'unit': 'kg',
      'unit_cost': 2,
      'total_cost': riceQuantity * 2,
      'status': 'in_stock',
    },
    {
      'id': 'flour',
      'name': 'Flour',
      'category': 'Dry Goods',
      'quantity': 8,
      'min_required': 5,
      'max_capacity': 20,
      'unit': 'kg',
      'unit_cost': 3,
      'total_cost': 24,
      'status': 'in_stock',
    },
    {
      'id': 'sugar',
      'name': 'Sugar',
      'category': 'Baking',
      'quantity': 1,
      'min_required': 5,
      'max_capacity': 20,
      'unit': 'kg',
      'unit_cost': 3,
      'total_cost': 3,
      'status': 'critical',
      'added_in_period': false,
      'used_in_period': false,
    },
  ];

  return {
    'items': items,
    'filtered_items': items,
    'categories': ['Baking', 'Dry Goods'],
    'stats': {
      'expenditure': 44,
      'total_items': 3,
      'added_item_count': 0,
      'used_item_count': 0,
      'needs_restock_count': 1,
    },
  };
}

Map<String, dynamic> _responseWithItemCount(int count) {
  final response = _response(riceQuantity: 10);
  final items = List<Map<String, dynamic>>.from(
    (response['items'] as List).map(
      (item) => Map<String, dynamic>.from(item as Map),
    ),
  );
  for (var index = items.length; index < count; index++) {
    items.add({
      ...items.first,
      'id': 'item-$index',
      'name': 'Item $index',
    });
  }
  response['items'] = items;
  response['filtered_items'] = items;
  return response;
}

class _MemoryInventoryCache extends InventoryCache {
  final Map<String, Map<String, dynamic>> snapshots = {};

  @override
  Future<Map<String, dynamic>?> read(String key) async {
    final snapshot = snapshots[key];
    return snapshot == null ? null : Map<String, dynamic>.from(snapshot);
  }

  @override
  Future<void> write(String key, Map<String, dynamic> snapshot) async {
    snapshots[key] = Map<String, dynamic>.from(snapshot);
  }
}
