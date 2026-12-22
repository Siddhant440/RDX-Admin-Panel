import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/core/store/order_screen_cache.dart';
import 'package:rdx_admin/models/order_model.dart';
import 'package:rdx_admin/models/order_page.dart';
import 'package:rdx_admin/providers/live_orders_provider.dart';
import 'package:rdx_admin/services/order_service.dart';

void main() {
  test('order sections load six at a time independently and cache loaded pages',
      () async {
    final service = _PagedOrderService([
      ..._orders('preparing', OrderStatus.preparing),
      ..._orders('served', OrderStatus.delivered),
      ..._orders('staff-cancelled', OrderStatus.cancelled),
      ..._orders('app-orders', OrderStatus.pending, OrderSource.app),
      ..._orders('app-preparing', OrderStatus.preparing, OrderSource.app),
      ..._orders('app-ready', OrderStatus.ready, OrderSource.app),
      ..._orders('app-delivered', OrderStatus.delivered, OrderSource.app),
      ..._orders('app-cancelled', OrderStatus.cancelled, OrderSource.app),
    ]);
    final cache = _MemoryOrderScreenCache();
    final provider = LiveOrdersProvider(service, screenCache: cache);
    addTearDown(provider.dispose);

    await provider.load();
    await Future<void>.delayed(Duration.zero);

    final preparingBefore = _view(provider, 'staff:preparing');
    final servedBefore = _view(provider, 'staff:served');
    expect(preparingBefore, equals(_view(provider, 'staff:preparing')));
    expect(preparingBefore.orderIds, hasLength(OrderService.liveOrderPageSize));
    expect(servedBefore.orderIds, hasLength(OrderService.liveOrderPageSize));
    for (final key in [
      'staff:cancelled',
      'app:orders',
      'app:preparing',
      'app:ready',
      'app:delivered',
      'app:cancelled',
    ]) {
      expect(_view(provider, key).orderIds,
          hasLength(OrderService.liveOrderPageSize));
    }

    await provider.loadMoreSection('staff:preparing');

    expect(_view(provider, 'staff:preparing').orderIds, hasLength(8));
    expect(_view(provider, 'staff:served').orderIds, hasLength(6));
    expect(service.fetches, ['staff:preparing']);
    expect(cache.snapshots['staff:preparing']?['orders'], hasLength(8));

    final restored = LiveOrdersProvider(service, screenCache: cache);
    addTearDown(restored.dispose);
    await restored.load();
    expect(_view(restored, 'staff:preparing').orderIds, hasLength(8));
  });
}

OrderSectionView _view(LiveOrdersProvider provider, String key) {
  final statuses = switch (key) {
    'staff:preparing' => const [
        OrderStatus.pending,
        OrderStatus.preparing,
        OrderStatus.ready,
      ],
    'staff:served' || 'app:delivered' => const [OrderStatus.delivered],
    'staff:cancelled' || 'app:cancelled' => const [OrderStatus.cancelled],
    'app:preparing' => const [OrderStatus.preparing],
    'app:ready' => const [OrderStatus.ready],
    _ => const [OrderStatus.pending],
  };
  return provider.sectionView(
    key,
    statuses: statuses,
    source: key.startsWith('app:') ? OrderSource.app : OrderSource.staff,
  );
}

List<OrderModel> _orders(
  String prefix,
  OrderStatus status, [
  OrderSource source = OrderSource.staff,
]) =>
    [
      for (var index = 0; index < 8; index++)
        OrderModel(
          id: '$prefix-$index',
          customerName: 'Customer $index',
          customerPhone: '',
          deliveryAddress: '',
          status: status,
          total: 0,
          createdAt: DateTime(2026, 12, 1, 0, index),
          items: const [],
          orderSource: source,
          paymentStatus: PaymentStatus.unpaid,
        ),
    ];

class _MemoryOrderScreenCache extends OrderScreenCache {
  final Map<String, Map<String, dynamic>> snapshots = {};

  @override
  Future<Map<String, dynamic>?> read(String sectionKey) async =>
      snapshots[sectionKey];

  @override
  Future<void> write(
    String sectionKey,
    Map<String, dynamic> snapshot,
  ) async {
    snapshots[sectionKey] = Map<String, dynamic>.from(snapshot);
  }
}

class _PagedOrderService implements OrderService {
  _PagedOrderService(this.orders);

  final List<OrderModel> orders;
  final List<String> fetches = [];

  @override
  Future<int> countOrders({
    required List<OrderStatus> statuses,
    OrderSource? source,
    PaymentStatus? paymentStatus,
  }) async =>
      _matching(statuses, source ?? OrderSource.staff, paymentStatus).length;

  @override
  Stream<OrderPage> watchOrderPage({
    required List<OrderStatus> statuses,
    required OrderSource source,
    PaymentStatus? paymentStatus,
  }) =>
      Stream.value(_page(_matching(statuses, source, paymentStatus)));

  @override
  Future<OrderPage> fetchOrderPage({
    required List<OrderStatus> statuses,
    required OrderSource source,
    required OrderPageCursor cursor,
    PaymentStatus? paymentStatus,
  }) async {
    fetches.add(
      source == OrderSource.staff && statuses.contains(OrderStatus.delivered)
          ? 'staff:served'
          : 'staff:preparing',
    );
    final remaining = _matching(statuses, source, paymentStatus).where(
      (order) =>
          order.createdAt.isBefore(cursor.createdAt) ||
          (order.createdAt == cursor.createdAt &&
              order.id.compareTo(cursor.id) < 0),
    );
    return _page(remaining.toList());
  }

  List<OrderModel> _matching(
    List<OrderStatus> statuses,
    OrderSource source,
    PaymentStatus? paymentStatus,
  ) =>
      orders
          .where((order) =>
              statuses.contains(order.status) &&
              order.orderSource == source &&
              (paymentStatus == null || order.paymentStatus == paymentStatus))
          .toList();

  OrderPage _page(List<OrderModel> source) {
    source.sort((first, second) {
      final byDate = second.createdAt.compareTo(first.createdAt);
      return byDate != 0 ? byDate : second.id.compareTo(first.id);
    });
    final pageOrders = source.take(OrderService.liveOrderPageSize).toList();
    return OrderPage(
      orders: pageOrders,
      hasMore: source.length > OrderService.liveOrderPageSize,
      cursor: pageOrders.isEmpty
          ? null
          : OrderPageCursor(
              createdAt: pageOrders.last.createdAt,
              id: pageOrders.last.id,
            ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
