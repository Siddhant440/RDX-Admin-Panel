import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/store/order_screen_cache.dart';
import '../models/order_model.dart';
import '../models/order_page.dart';
import '../services/order_service.dart';

class LiveOrdersProvider extends ChangeNotifier {
  LiveOrdersProvider(
    this._service, {
    OrderScreenCache? screenCache,
    this.maxCacheAge = const Duration(minutes: 10),
  }) : _screenCache = screenCache ?? OrderScreenCache();

  static const int pageSize = OrderService.liveOrderPageSize;

  List<OrderModel> _orders = [];
  final Map<String, OrderModel> _ordersById = {};
  final Map<String, _OrderSectionState> _sections = {};
  final Map<String, StreamSubscription<OrderPage>> _sectionSubscriptions = {};
  final Set<String> _initialSections = {};
  final OrderService _service;
  final OrderScreenCache _screenCache;
  final Duration maxCacheAge;
  bool isLoading = false;
  String? errorMessage;
  bool _started = false;
  bool _disposed = false;
  bool _statsLoadFailed = false;
  ({
    int totalOrders,
    int liveCount,
    int appCount,
    int pendingPaymentCount,
  })? _serverOverviewStats;

  static final Map<String, _OrderSectionDefinition> _sectionDefinitions = {
    'staff:preparing': _OrderSectionDefinition(
      source: OrderSource.staff,
      statuses: const [
        OrderStatus.pending,
        OrderStatus.preparing,
        OrderStatus.ready,
      ],
    ),
    'staff:served': _OrderSectionDefinition(
      source: OrderSource.staff,
      statuses: const [OrderStatus.delivered],
    ),
    'staff:cancelled': _OrderSectionDefinition(
      source: OrderSource.staff,
      statuses: const [OrderStatus.cancelled],
    ),
    'app:orders': _OrderSectionDefinition(
      source: OrderSource.app,
      statuses: const [OrderStatus.pending],
    ),
    'app:preparing': _OrderSectionDefinition(
      source: OrderSource.app,
      statuses: const [OrderStatus.preparing],
    ),
    'app:ready': _OrderSectionDefinition(
      source: OrderSource.app,
      statuses: const [OrderStatus.ready],
    ),
    'app:delivered': _OrderSectionDefinition(
      source: OrderSource.app,
      statuses: const [OrderStatus.delivered],
    ),
    'app:cancelled': _OrderSectionDefinition(
      source: OrderSource.app,
      statuses: const [OrderStatus.cancelled],
    ),
    'app:pending-payment': _OrderSectionDefinition(
      source: OrderSource.app,
      statuses: const [OrderStatus.ready, OrderStatus.delivered],
      paymentStatus: PaymentStatus.unpaid,
    ),
  };

  void _log(String message) {
    if (kDebugMode) debugPrint('[LiveOrdersProvider] $message');
  }

  List<OrderModel> get pending =>
      _orders.where((o) => o.status == OrderStatus.pending).toList();

  /// Legacy getter for orders still in the pending status.
  List<OrderModel> get live => pending;
  List<OrderModel> get preparing =>
      _orders.where((o) => o.status == OrderStatus.preparing).toList();
  List<OrderModel> get ready =>
      _orders.where((o) => o.status == OrderStatus.ready).toList();
  List<OrderModel> get delivered =>
      _orders.where((o) => o.status == OrderStatus.delivered).toList();

  /// Orders placed by customers through the app (not staff POS).
  List<OrderModel> get appOrders =>
      _orders.where((o) => o.orderSource == OrderSource.app).toList();

  /// Staff / restaurant POS (walk-in) orders only — Create Order screen.
  List<OrderModel> get staffOrders =>
      _orders.where((o) => o.orderSource == OrderSource.staff).toList();

  // ── Walk-in (staff POS) by status ──────────────────────────────────────
  List<OrderModel> get liveWalkIn =>
      pending.where((o) => o.orderSource == OrderSource.staff).toList();
  List<OrderModel> get preparingWalkIn =>
      preparing.where((o) => o.orderSource == OrderSource.staff).toList();
  List<OrderModel> get readyWalkIn =>
      ready.where((o) => o.orderSource == OrderSource.staff).toList();
  List<OrderModel> get deliveredWalkIn =>
      delivered.where((o) => o.orderSource == OrderSource.staff).toList();

  // ── App (customer) by status ───────────────────────────────────────────
  /// Active app orders on the board (pending / preparing / ready).
  List<OrderModel> get appOrdersActive => appOrders
      .where(
        (o) =>
            o.status == OrderStatus.pending ||
            o.status == OrderStatus.preparing ||
            o.status == OrderStatus.ready,
      )
      .toList();
  List<OrderModel> get liveApp =>
      pending.where((o) => o.orderSource == OrderSource.app).toList();
  List<OrderModel> get preparingApp =>
      preparing.where((o) => o.orderSource == OrderSource.app).toList();
  List<OrderModel> get readyApp =>
      ready.where((o) => o.orderSource == OrderSource.app).toList();
  List<OrderModel> get deliveredApp =>
      delivered.where((o) => o.orderSource == OrderSource.app).toList();

  List<OrderModel> get cancelled =>
      _orders.where((o) => o.status == OrderStatus.cancelled).toList();
  List<OrderModel> get cancelledWalkIn =>
      cancelled.where((o) => o.orderSource == OrderSource.staff).toList();
  List<OrderModel> get cancelledApp =>
      cancelled.where((o) => o.orderSource == OrderSource.app).toList();

  OrderModel? orderById(String id) => _ordersById[id];

  List<OrderModel> searchOrders({
    required String query,
    required OrderSource source,
  }) {
    final normalizedQuery = query.trim().toLowerCase();
    if (normalizedQuery.isEmpty) return const [];

    final phoneDigits = normalizedQuery.replaceAll(RegExp(r'\D'), '');
    final isPhoneQuery = RegExp(r'^[+0-9\s().-]+$').hasMatch(normalizedQuery) &&
        phoneDigits.isNotEmpty;

    return _orders.where((order) {
      if (order.orderSource != source) return false;
      if (order.id.toLowerCase().contains(normalizedQuery) ||
          order.customerName.toLowerCase().contains(normalizedQuery) ||
          (order.tableNumber?.toLowerCase().contains(normalizedQuery) ??
              false)) {
        return true;
      }

      if (!isPhoneQuery) return false;
      final orderPhone = order.customerPhone.replaceAll(RegExp(r'\D'), '');
      return orderPhone.contains(phoneDigits);
    }).toList();
  }

  List<String> orderIdsFor({
    required List<OrderStatus> statuses,
    required OrderSource source,
    PaymentStatus? paymentStatus,
  }) {
    return _orders
        .where(
          (order) =>
              statuses.contains(order.status) &&
              order.orderSource == source &&
              (paymentStatus == null || order.paymentStatus == paymentStatus),
        )
        .map((order) => order.id)
        .toList(growable: false);
  }

  OrderSectionView sectionView(
    String key, {
    required List<OrderStatus> statuses,
    required OrderSource source,
    PaymentStatus? paymentStatus,
    String searchQuery = '',
  }) {
    final section = _sections[key];
    final query = searchQuery.trim().toLowerCase();
    final phoneDigits = query.replaceAll(RegExp(r'\D'), '');
    final isPhoneQuery =
        RegExp(r'^[+0-9\s().-]+$').hasMatch(query) && phoneDigits.isNotEmpty;
    final matchingOrders = (section?.orders ?? const <OrderModel>[]).where(
      (order) {
        if (!statuses.contains(order.status) ||
            order.orderSource != source ||
            (paymentStatus != null && order.paymentStatus != paymentStatus)) {
          return false;
        }
        if (query.isEmpty) return true;
        if (order.id.toLowerCase().contains(query) ||
            order.customerName.toLowerCase().contains(query) ||
            (order.tableNumber?.toLowerCase().contains(query) ?? false)) {
          return true;
        }
        if (!isPhoneQuery) return false;
        return order.customerPhone.replaceAll(RegExp(r'\D'), '').contains(
              phoneDigits,
            );
      },
    );
    final matchingIds =
        matchingOrders.map((order) => order.id).toList(growable: false);
    return OrderSectionView(
      orderIds: matchingIds,
      hasMore: section?.hasMore ?? false,
      isLoadingMore: section?.isLoadingMore ?? false,
      error: section?.error,
    );
  }

  Future<void> loadMoreSection(String key) async {
    final definition = _sectionDefinitions[key];
    final section = _sections[key];
    if (definition == null ||
        section == null ||
        !section.hasMore ||
        section.isLoadingMore ||
        section.cursor == null) {
      return;
    }

    section.isLoadingMore = true;
    section.error = null;
    _notify();
    try {
      final page = await _service.fetchOrderPage(
        statuses: definition.statuses,
        source: definition.source,
        cursor: section.cursor!,
        paymentStatus: definition.paymentStatus,
      );
      if (_disposed) return;
      final existingIds = section.orders.map((order) => order.id).toSet();
      section.orders = <OrderModel>[
        ...section.orders,
        ...page.orders.where((order) => !existingIds.contains(order.id)),
      ]..sort(_sortNewestFirst);
      section.cursor = page.cursor ?? section.cursor;
      section.hasMore = page.hasMore;
      section.error = null;
      _syncOrders();
      await _writeSectionCache(key, section);
    } catch (error) {
      if (_disposed) return;
      section.error = 'Could not load more orders. Check your connection.';
      _log('Section $key pagination failed: $error');
    } finally {
      section.isLoadingMore = false;
      _notify();
    }
  }

  ({
    int totalOrders,
    int liveCount,
    int appCount,
    int pendingPaymentCount,
  }) get overviewStats {
    final serverStats = _serverOverviewStats;
    if (serverStats != null) return serverStats;

    final liveCount = staffOrders
        .where(
          (order) =>
              order.status == OrderStatus.pending ||
              order.status == OrderStatus.preparing ||
              order.status == OrderStatus.ready,
        )
        .length;
    final appCount = appOrdersActive.length;
    final completedPaidCount = delivered
        .where((order) => order.paymentStatus == PaymentStatus.paid)
        .length;
    final pendingPaymentCount = _orders.where((order) {
      if (!order.isUnpaid || order.status == OrderStatus.cancelled) {
        return false;
      }
      return order.orderSource == OrderSource.staff ||
          order.status == OrderStatus.ready ||
          order.status == OrderStatus.delivered;
    }).length;

    return (
      totalOrders: liveCount + appCount + completedPaidCount,
      liveCount: liveCount,
      appCount: appCount,
      pendingPaymentCount: pendingPaymentCount,
    );
  }

  Future<void> load() async {
    if (_started) return;
    _started = true;
    isLoading = true;
    errorMessage =
        _statsLoadFailed ? 'Order statistics could not be refreshed.' : null;
    _initialSections.addAll(_sectionDefinitions.keys);
    _notify();

    final cachedSections = await Future.wait(
      _sectionDefinitions.keys.map(
        (key) async => MapEntry(key, await _screenCache.read(key)),
      ),
    );
    if (_disposed) return;
    for (final entry in cachedSections) {
      final snapshot = entry.value;
      if (snapshot == null) continue;
      final savedAt = DateTime.tryParse('${snapshot['saved_at'] ?? ''}');
      if (savedAt == null || DateTime.now().difference(savedAt) > maxCacheAge) {
        continue;
      }
      _applyCachedSection(entry.key, snapshot);
    }
    _syncOrders();
    isLoading = _orders.isEmpty && _initialSections.isNotEmpty;
    _notify();

    for (final entry in _sectionDefinitions.entries) {
      final key = entry.key;
      final definition = entry.value;
      final subscription = _service
          .watchOrderPage(
        statuses: definition.statuses,
        source: definition.source,
        paymentStatus: definition.paymentStatus,
      )
          .listen(
        (page) {
          if (_disposed) return;
          _applyFirstPage(key, page);
          _initialSections.remove(key);
          isLoading = _orders.isEmpty && _initialSections.isNotEmpty;
          errorMessage = null;
          _notify();
          unawaited(_writeSectionCache(key, _sections[key]!));
        },
        onError: (Object error, StackTrace stackTrace) {
          _log('Section $key stream failed (${error.runtimeType}): $error');
          _initialSections.remove(key);
          isLoading = _orders.isEmpty && _initialSections.isNotEmpty;
          errorMessage ??= 'Live order updates are unavailable.';
          _notify();
        },
      );
      _sectionSubscriptions[key] = subscription;
    }
    unawaited(_loadOverviewStats());
  }

  Future<void> _loadOverviewStats() async {
    try {
      final counts = await Future.wait([
        _service.countOrders(
          statuses: const [
            OrderStatus.pending,
            OrderStatus.preparing,
            OrderStatus.ready,
          ],
          source: OrderSource.staff,
        ),
        _service.countOrders(
          statuses: const [
            OrderStatus.pending,
            OrderStatus.preparing,
            OrderStatus.ready,
          ],
          source: OrderSource.app,
        ),
        _service.countOrders(
          statuses: const [OrderStatus.delivered],
          paymentStatus: PaymentStatus.paid,
        ),
        _service.countOrders(
          statuses: const [
            OrderStatus.pending,
            OrderStatus.preparing,
            OrderStatus.ready,
            OrderStatus.delivered,
            OrderStatus.paymentPending,
          ],
          source: OrderSource.staff,
          paymentStatus: PaymentStatus.unpaid,
        ),
        _service.countOrders(
          statuses: const [OrderStatus.ready, OrderStatus.delivered],
          source: OrderSource.app,
          paymentStatus: PaymentStatus.unpaid,
        ),
      ]);
      if (_disposed) return;
      final liveCount = counts[0];
      final appCount = counts[1];
      _serverOverviewStats = (
        totalOrders: liveCount + appCount + counts[2],
        liveCount: liveCount,
        appCount: appCount,
        pendingPaymentCount: counts[3] + counts[4],
      );
      _notify();
    } catch (error) {
      _log('Could not refresh order overview counts: $error');
      if (_disposed) return;
      _statsLoadFailed = true;
      errorMessage ??= 'Order statistics could not be refreshed.';
      _notify();
    }
  }

  Future<void> retry() async {
    for (final subscription in _sectionSubscriptions.values) {
      await subscription.cancel();
    }
    _sectionSubscriptions.clear();
    _started = false;
    _initialSections.clear();
    _statsLoadFailed = false;
    errorMessage = null;
    await load();
  }

  void _applyCachedSection(String key, Map<String, dynamic> snapshot) {
    final orders = (snapshot['orders'] as List? ?? const [])
        .whereType<Map>()
        .map(
          (order) => OrderModel.fromJson(Map<String, dynamic>.from(order)),
        )
        .toList()
      ..sort(_sortNewestFirst);
    OrderPageCursor? cursor;
    final rawCursor = snapshot['cursor'];
    if (rawCursor is Map) {
      try {
        cursor = OrderPageCursor.fromMap(Map<String, dynamic>.from(rawCursor));
      } on FormatException {
        cursor = null;
      }
    }
    if (cursor == null && orders.isNotEmpty) {
      cursor = OrderPageCursor(
        createdAt: orders.last.createdAt,
        id: orders.last.id,
      );
    }
    _sections[key] = _OrderSectionState(
      orders: orders,
      cursor: cursor,
      hasMore: snapshot['has_more'] == true,
    );
  }

  void _applyFirstPage(String key, OrderPage page) {
    final previous = _sections[key];
    final firstPageIds = page.orders.map((order) => order.id).toSet();
    final olderOrders = page.hasMore
        ? (previous?.orders ?? const <OrderModel>[])
            .where((order) => !firstPageIds.contains(order.id))
        : const <OrderModel>[];
    final List<OrderModel> merged = [...page.orders, ...olderOrders]
      ..sort(_sortNewestFirst);
    final cursor = merged.isEmpty
        ? null
        : OrderPageCursor(
            createdAt: merged.last.createdAt,
            id: merged.last.id,
          );
    _sections[key] = _OrderSectionState(
      orders: merged,
      cursor: cursor,
      hasMore: page.hasMore,
    );
    _syncOrders();
  }

  Future<void> _writeSectionCache(
    String key,
    _OrderSectionState section,
  ) {
    return _screenCache.write(key, {
      'orders': section.orders
          .map(
            (order) => {
              ...order.toJson(),
              'id': order.id,
              'created_at': order.createdAt.toIso8601String(),
            }..remove('updated_at'),
          )
          .toList(),
      'cursor': section.cursor?.toMap(),
      'has_more': section.hasMore,
      'saved_at': DateTime.now().toIso8601String(),
    });
  }

  void _syncOrders() {
    final byId = <String, OrderModel>{};
    for (final section in _sections.values) {
      for (final order in section.orders) {
        byId[order.id] = order;
      }
    }
    _orders = byId.values.toList()..sort(_sortNewestFirst);
    _ordersById
      ..clear()
      ..addEntries(_orders.map((order) => MapEntry(order.id, order)));
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  static int _sortNewestFirst(OrderModel first, OrderModel second) =>
      second.createdAt.compareTo(first.createdAt);

  /// Marks the order as cancelled. Order is kept (not deleted) for history.
  Future<void> cancelOrder(OrderModel order, {String? reason}) async {
    if (order.status == OrderStatus.cancelled) return;
    await _service.updateOrderStatus(
      orderId: order.id,
      newStatus: OrderStatus.cancelled,
      reason: reason,
    );
    applyOrderUpdate(order.copyWith(status: OrderStatus.cancelled));
  }

  Future<void> advanceStatus(OrderModel order) async {
    final next = order.status.nextStatus;
    if (next == null) {
      throw StateError('Order ${order.id} has no next status.');
    }
    _log(
      'Status advance requested (order: ${order.id}, '
      '${order.status.name} -> ${next.name}).',
    );
    try {
      await _service.updateOrderStatus(orderId: order.id, newStatus: next);
      _log('Status update accepted by service (order: ${order.id}).');
      applyOrderUpdate(order.copyWith(status: next));
    } catch (error) {
      _log(
        'Status advance failed (order: ${order.id}, '
        '${order.status.name} -> ${next.name}, '
        '${error.runtimeType}): $error',
      );
      rethrow;
    }
  }

  Future<void> advanceLiveStatus(OrderModel order) async {
    if (order.orderSource != OrderSource.staff) {
      throw StateError('Only live staff orders use the live status flow.');
    }

    final OrderStatus? next;
    switch (order.status) {
      case OrderStatus.pending:
        next = OrderStatus.preparing;
      case OrderStatus.preparing:
      case OrderStatus.ready:
        next = OrderStatus.delivered;
      case OrderStatus.paymentPending:
      case OrderStatus.cancelled:
      case OrderStatus.delivered:
        next = null;
    }
    if (next == null) {
      throw StateError('Order ${order.id} has no next live status.');
    }

    _log(
      'Live status advance requested (order: ${order.id}, '
      '${order.status.name} -> ${next.name}).',
    );
    await _service.updateOrderStatus(orderId: order.id, newStatus: next);
    applyOrderUpdate(order.copyWith(status: next));
  }

  Future<void> deleteCancelledOrders({
    required OrderSource source,
  }) async {
    final deletedIds = await _service.deleteCancelledOrders(source: source);
    if (deletedIds.isEmpty) return;

    for (final entry in _sections.entries) {
      entry.value.orders.removeWhere((order) => deletedIds.contains(order.id));
      unawaited(_writeSectionCache(entry.key, entry.value));
    }
    _syncOrders();
    _notify();
  }

  void applyOrderUpdate(OrderModel updatedOrder) {
    final wasLoaded = _ordersById.containsKey(updatedOrder.id);
    if (!wasLoaded) return;

    for (final entry in _sections.entries) {
      final definition = _sectionDefinitions[entry.key]!;
      final loadedCount = entry.value.orders.length;
      entry.value.orders.removeWhere((order) => order.id == updatedOrder.id);
      if (definition.matches(updatedOrder)) {
        entry.value.orders.add(updatedOrder);
        entry.value.orders.sort(_sortNewestFirst);
        if (loadedCount > 0 && entry.value.orders.length > loadedCount) {
          entry.value.orders.removeLast();
        }
      }
      unawaited(_writeSectionCache(entry.key, entry.value));
    }
    _syncOrders();
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final subscription in _sectionSubscriptions.values) {
      unawaited(subscription.cancel());
    }
    _sectionSubscriptions.clear();
    super.dispose();
  }
}

class _OrderSectionDefinition {
  final OrderSource source;
  final List<OrderStatus> statuses;
  final PaymentStatus? paymentStatus;

  const _OrderSectionDefinition({
    required this.statuses,
    required this.source,
    this.paymentStatus,
  });

  bool matches(OrderModel order) {
    return statuses.contains(order.status) &&
        order.orderSource == source &&
        (paymentStatus == null || order.paymentStatus == paymentStatus);
  }
}

class _OrderSectionState {
  _OrderSectionState({
    required this.orders,
    required this.cursor,
    required this.hasMore,
  })  : isLoadingMore = false,
        error = null;

  List<OrderModel> orders;
  OrderPageCursor? cursor;
  bool hasMore;
  bool isLoadingMore;
  String? error;
}

class OrderSectionView {
  const OrderSectionView({
    required this.orderIds,
    required this.hasMore,
    required this.isLoadingMore,
    this.error,
  });

  final List<String> orderIds;
  final bool hasMore;
  final bool isLoadingMore;
  final String? error;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is OrderSectionView &&
          listEquals(other.orderIds, orderIds) &&
          other.hasMore == hasMore &&
          other.isLoadingMore == isLoadingMore &&
          other.error == error;

  @override
  int get hashCode => Object.hash(
        Object.hashAll(orderIds),
        hasMore,
        isLoadingMore,
        error,
      );
}

/// Riverpod binding for [LiveOrdersProvider].
final liveOrdersProvider = ChangeNotifierProvider<LiveOrdersProvider>(
  (ref) => LiveOrdersProvider(OrderService()),
);
