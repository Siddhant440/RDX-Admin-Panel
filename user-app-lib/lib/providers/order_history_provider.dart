import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/order_history_item_model.dart';
import '../models/order_model.dart';
import '../services/order_service.dart';
import 'auth_provider.dart';
import 'order_provider.dart';

class OrdersPageState {
  const OrdersPageState({
    this.items = const [],
    this.page = -1,
    this.hasMore = true,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.error,
  });

  final List<OrderModel> items;
  final int page;
  final bool hasMore;
  final bool isLoading;
  final bool isLoadingMore;
  final String? error;

  OrdersPageState copyWith({
    List<OrderModel>? items,
    int? page,
    bool? hasMore,
    bool? isLoading,
    bool? isLoadingMore,
    String? error,
    bool clearError = false,
  }) {
    return OrdersPageState(
      items: items ?? this.items,
      page: page ?? this.page,
      hasMore: hasMore ?? this.hasMore,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class OrdersPaginationController extends StateNotifier<OrdersPageState> {
  OrdersPaginationController(this._service) : super(const OrdersPageState()) {
    loadInitial();
  }

  final OrderService _service;
  static const pageSize = OrderService.defaultUserOrdersPageSize;
  UserOrdersPageCursor? _cursor;
  int _loadGeneration = 0;

  Future<void> loadInitial() async {
    final generation = ++_loadGeneration;
    _cursor = null;
    state = const OrdersPageState(isLoading: true);
    try {
      final result = await _service.fetchUserOrdersPage(pageSize: pageSize);
      if (generation != _loadGeneration) return;
      _cursor = result.nextCursor;
      state = OrdersPageState(
        items: result.items,
        page: 0,
        hasMore: result.hasMore,
      );
    } catch (error) {
      if (generation != _loadGeneration) return;
      state = OrdersPageState(error: error.toString());
    }
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.isLoading || state.isLoadingMore) return;
    final generation = _loadGeneration;
    state = state.copyWith(isLoadingMore: true, clearError: true);
    try {
      final result = await _service.fetchUserOrdersPage(
        cursor: _cursor,
        pageSize: pageSize,
      );
      if (generation != _loadGeneration) return;
      final existingIds = state.items.map((order) => order.id).toSet();
      final merged = [
        ...state.items,
        ...result.items.where((order) => !existingIds.contains(order.id)),
      ];
      _cursor = result.nextCursor;
      state = state.copyWith(
        items: merged,
        page: state.page + 1,
        hasMore: result.hasMore,
        isLoadingMore: false,
      );
    } catch (error) {
      if (generation != _loadGeneration) return;
      state = state.copyWith(
        isLoadingMore: false,
        error: error.toString(),
      );
    }
  }

  Future<void> refresh() => loadInitial();
}

final userOrdersProvider = StreamProvider<List<OrderModel>>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(orderServiceProvider).watchUserOrders();
});

final ordersPaginationProvider =
    StateNotifierProvider<OrdersPaginationController, OrdersPageState>((ref) {
  ref.watch(authStateProvider);
  return OrdersPaginationController(ref.watch(orderServiceProvider));
});

final paginatedOrderHistoryProvider =
    Provider<AsyncValue<List<OrderHistoryItemModel>>>((ref) {
  final pageState = ref.watch(ordersPaginationProvider);
  final liveOrdersAsync = ref.watch(userOrdersProvider);

  if (pageState.error != null && pageState.items.isEmpty) {
    return AsyncError<List<OrderHistoryItemModel>>(
      pageState.error!,
      StackTrace.current,
    );
  }

  return liveOrdersAsync.when(
    loading: () => pageState.isLoading && pageState.items.isEmpty
        ? const AsyncLoading<List<OrderHistoryItemModel>>()
        : AsyncData(
            pageState.items.map(OrderHistoryItemModel.fromOrder).toList(),
          ),
    error: (error, stackTrace) => AsyncError<List<OrderHistoryItemModel>>(
      error,
      stackTrace,
    ),
    data: (liveOrders) {
      final mergedOrders = <String, OrderModel>{
        for (final order in pageState.items) order.id: order,
      };
      for (final order in liveOrders) {
        final isActive = OrderHistoryItemModel.fromOrder(order).isActive;
        if (mergedOrders.containsKey(order.id) || isActive) {
          mergedOrders[order.id] = order;
        }
      }

      final orders = mergedOrders.values.toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return AsyncData(orders.map(OrderHistoryItemModel.fromOrder).toList());
    },
  );
});

final orderHistoryProvider =
    Provider<AsyncValue<List<OrderHistoryItemModel>>>((ref) {
  final ordersAsync = ref.watch(userOrdersProvider);
  return ordersAsync.whenData(
    (orders) => orders.map(OrderHistoryItemModel.fromOrder).toList(),
  );
});

final totalOrdersCountProvider = Provider<AsyncValue<int>>((ref) {
  final ordersAsync = ref.watch(userOrdersProvider);
  return ordersAsync.whenData((orders) => orders.length);
});
