import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/core/store/order_screen_cache.dart';
import 'package:rdx_admin/core/theme/app_colors.dart';
import 'package:rdx_admin/models/notification_model.dart';
import 'package:rdx_admin/models/order_model.dart';
import 'package:rdx_admin/models/order_page.dart';
import 'package:rdx_admin/providers/live_orders_provider.dart';
import 'package:rdx_admin/providers/notification_provider.dart';
import 'package:rdx_admin/providers/order_providers.dart';
import 'package:rdx_admin/core/router/app_router.dart';
import 'package:rdx_admin/screens/order/order_details_screen.dart';
import 'package:rdx_admin/screens/order/live_orders_screen.dart';
import 'package:rdx_admin/services/notification_service.dart';
import 'package:rdx_admin/services/order_service.dart';
import 'package:rdx_admin/core/utils/responsive_size.dart';

void main() {
  test('unpaid orders can advance to delivered', () async {
    final service = _FakeOrderService([_appOrder('order-unpaid')]);
    final liveOrders = LiveOrdersProvider(
      service,
      screenCache: _TestOrderScreenCache(),
    );

    await liveOrders.advanceStatus(
      _appOrder('order-unpaid', status: OrderStatus.ready),
    );

    expect(service.statusUpdates, hasLength(1));
    expect(service.statusUpdates.single.orderId, 'order-unpaid');
    expect(service.statusUpdates.single.newStatus, OrderStatus.delivered);
  });

  test('live preparing orders advance directly to served', () async {
    final service = _FakeOrderService([
      _staffOrder('live-order', status: OrderStatus.preparing),
    ]);
    final liveOrders = LiveOrdersProvider(
      service,
      screenCache: _TestOrderScreenCache(),
    );

    await liveOrders.advanceLiveStatus(
      _staffOrder('live-order', status: OrderStatus.preparing),
    );

    expect(service.statusUpdates, hasLength(1));
    expect(service.statusUpdates.single.newStatus, OrderStatus.delivered);
  });

  testWidgets('live board only shows preparing, served, and cancelled',
      (tester) async {
    final service = _FakeOrderService([
      _staffOrder('live-preparing', status: OrderStatus.preparing),
      _staffOrder('live-served', status: OrderStatus.delivered),
      _staffOrder('live-cancelled', status: OrderStatus.cancelled),
    ]);
    final liveOrders = LiveOrdersProvider(
      service,
      screenCache: _TestOrderScreenCache(),
    );
    final notifications = NotificationProvider(_FakeNotificationService());
    await liveOrders.load();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          liveOrdersProvider.overrideWith((ref) => liveOrders),
          notificationProvider.overrideWith((ref) => notifications),
          orderServiceProvider.overrideWithValue(service),
        ],
        child: const MaterialApp(home: LiveOrdersScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(liveOrders.overviewStats.liveCount, 1);
    expect(liveOrders.overviewStats.pendingPaymentCount, 2);
    expect(
      find.byKey(const ValueKey('live-orders-section-PREPARING')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('live-orders-section-SERVED')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('live-orders-section-CANCELLED')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('live-orders-section-LIVE ORDERS')),
      findsNothing,
    );
    expect(
        find.byKey(const ValueKey('live-orders-section-READY')), findsNothing);
    expect(find.text('Mark Served'), findsOneWidget);
    expect(find.text('Pay Now'), findsNWidgets(2));
  });

  testWidgets('pending app orders can be accepted or rejected', (tester) async {
    final service = _FakeOrderService([
      _appOrder('order-1'),
      _appOrder('order-2'),
    ]);
    final liveOrders = LiveOrdersProvider(
      service,
      screenCache: _TestOrderScreenCache(),
    );
    final notifications = NotificationProvider(_FakeNotificationService());
    await liveOrders.load();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          liveOrdersProvider.overrideWith((ref) => liveOrders),
          notificationProvider.overrideWith((ref) => notifications),
          orderServiceProvider.overrideWithValue(service),
          orderDetailProvider('order-2').overrideWith(
            (ref) => Stream<OrderModel?>.value(_appOrder('order-2')),
          ),
        ],
        child: DefaultAssetBundle(
          bundle: _ReceiptLogoAssetBundle(),
          child: MaterialApp(
            onGenerateRoute: AppRoutes.generateRoute,
            home: const LiveOrdersScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final sourceSwitch =
        find.byKey(const ValueKey('live-orders-source-switch'));
    final liveOption = find.byKey(const ValueKey('live-orders-source-live'));
    final appOption = find.byKey(const ValueKey('live-orders-source-app'));
    final searchBar = find.byKey(const ValueKey('live-orders-search'));
    final statusTag = find.ancestor(
      of: find.text('Cancelled').first,
      matching: find.byType(InkWell),
    );
    final chipHeight = tester.getSize(statusTag).height;
    expect(
      tester.getSize(searchBar).height,
      closeTo(chipHeight + tester.element(searchBar).h(2), 0.1),
    );
    expect(
      tester.getSize(sourceSwitch).height,
      closeTo(chipHeight + tester.element(searchBar).h(1), 0.1),
    );
    expect(
      tester.getSize(liveOption).height,
      closeTo(tester.getSize(sourceSwitch).height, 0.1),
    );
    expect(
      tester.getRect(sourceSwitch).top,
      closeTo(tester.getRect(searchBar).top, 0.1),
    );
    expect(tester.widget<Material>(liveOption).color, AppColors.primary);
    final switchSurface = AppColors.of(tester.element(sourceSwitch)).surface;
    expect(tester.widget<Material>(appOption).color, switchSurface);
    await tester.tap(
      find.descendant(of: sourceSwitch, matching: find.text('Live')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: sourceSwitch, matching: find.text('App')),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<Material>(liveOption).color, switchSurface);
    expect(tester.widget<Material>(appOption).color, AppColors.primary);

    expect(find.text('Accept'), findsNWidgets(2));
    expect(find.text('Reject'), findsNWidgets(2));
    expect(find.text('Start Preparing'), findsNothing);
    expect(find.text('Pay Now'), findsNothing);

    await tester.ensureVisible(find.text('Reject').first);
    await tester.tap(find.text('Reject').first);
    await tester.pumpAndSettle();
    expect(service.statusUpdates.first.orderId, 'order-1');
    expect(service.statusUpdates.first.newStatus, OrderStatus.cancelled);
    expect(service.statusUpdates.first.reason, 'Rejected by restaurant');
    expect(
      find.byKey(const ValueKey('live-orders-section-CANCELLED')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('order-1')), findsOneWidget);

    await tester.ensureVisible(find.text('Accept').first);
    await tester.tap(find.text('Accept').first);
    await tester.pumpAndSettle();
    expect(service.statusUpdates.last.orderId, 'order-2');
    expect(service.statusUpdates.last.newStatus, OrderStatus.preparing);

    await tester.ensureVisible(find.byKey(const ValueKey('order-2')));
    await tester.tap(find.byKey(const ValueKey('order-2')));
    await tester.pumpAndSettle();
    expect(find.text('Order actions'), findsOneWidget);
    expect(find.text('Receipt'), findsOneWidget);
    expect(find.text('Out for delivery'), findsOneWidget);
    expect(find.text('Delivered'), findsOneWidget);
    expect(find.text('Ready'), findsNothing);
    expect(find.text('Served'), findsNothing);
    expect(find.text('Move to preparing'), findsOneWidget);
    await tester.tap(find.text('Move to preparing'));
    await tester.pumpAndSettle();
    expect(service.statusUpdates.last.orderId, 'order-2');
    expect(service.statusUpdates.last.newStatus, OrderStatus.preparing);
    expect(tester.takeException(), isNull);
  });
}

class _ReceiptLogoAssetBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    if (key == 'assets/images/logo/rdx_receipt_logo.png') {
      final bytes =
          await File('assets/images/logo/rdx_receipt_logo.png').readAsBytes();
      return ByteData.view(
        bytes.buffer,
        bytes.offsetInBytes,
        bytes.lengthInBytes,
      );
    }
    return rootBundle.load(key);
  }
}

OrderModel _appOrder(
  String id, {
  OrderStatus status = OrderStatus.pending,
}) =>
    OrderModel(
      id: id,
      customerName: 'Customer',
      customerPhone: '',
      deliveryAddress: '',
      status: status,
      total: 10,
      createdAt:
          id == 'order-2' ? DateTime(2026, 12, 1) : DateTime(2026, 12, 2),
      items: const [],
      orderSource: OrderSource.app,
      paymentStatus: PaymentStatus.unpaid,
    );

OrderModel _staffOrder(
  String id, {
  OrderStatus status = OrderStatus.preparing,
}) =>
    OrderModel(
      id: id,
      customerName: 'Walk-in',
      customerPhone: '',
      deliveryAddress: '',
      status: status,
      total: 10,
      createdAt: DateTime(2026, 12, 1),
      items: const [],
      orderSource: OrderSource.staff,
      paymentStatus: PaymentStatus.unpaid,
    );

class _TestOrderScreenCache extends OrderScreenCache {
  @override
  Future<Map<String, dynamic>?> read(String sectionKey) async => null;

  @override
  Future<void> write(
    String sectionKey,
    Map<String, dynamic> snapshot,
  ) async {}
}

class _FakeOrderService implements OrderService {
  _FakeOrderService(this.orders);

  final List<OrderModel> orders;
  final List<_StatusUpdate> statusUpdates = [];

  @override
  Stream<List<OrderModel>> watchLiveOrders({OrderSource? source}) =>
      Stream.value(
        source == null
            ? orders
            : orders.where((order) => order.orderSource == source).toList(),
      );

  @override
  Future<int> countOrders({
    required List<OrderStatus> statuses,
    OrderSource? source,
    PaymentStatus? paymentStatus,
  }) async =>
      orders
          .where((order) =>
              statuses.contains(order.status) &&
              (source == null || order.orderSource == source) &&
              (paymentStatus == null || order.paymentStatus == paymentStatus))
          .length;

  @override
  Stream<OrderPage> watchOrderPage({
    required List<OrderStatus> statuses,
    required OrderSource source,
    PaymentStatus? paymentStatus,
  }) =>
      Stream.value(_page(
        orders.where((order) =>
            statuses.contains(order.status) &&
            order.orderSource == source &&
            (paymentStatus == null || order.paymentStatus == paymentStatus)),
      ));

  @override
  Future<OrderPage> fetchOrderPage({
    required List<OrderStatus> statuses,
    required OrderSource source,
    required OrderPageCursor cursor,
    PaymentStatus? paymentStatus,
  }) async {
    final filtered = orders.where((order) =>
        statuses.contains(order.status) &&
        order.orderSource == source &&
        (paymentStatus == null || order.paymentStatus == paymentStatus) &&
        (order.createdAt.isBefore(cursor.createdAt) ||
            (order.createdAt == cursor.createdAt &&
                order.id.compareTo(cursor.id) < 0)));
    return _page(filtered);
  }

  OrderPage _page(Iterable<OrderModel> source) {
    final filtered = source.toList()
      ..sort((first, second) {
        final byDate = second.createdAt.compareTo(first.createdAt);
        return byDate != 0 ? byDate : second.id.compareTo(first.id);
      });
    final pageOrders = filtered.take(OrderService.liveOrderPageSize).toList();
    return OrderPage(
      orders: pageOrders,
      hasMore: filtered.length > OrderService.liveOrderPageSize,
      cursor: pageOrders.isEmpty
          ? null
          : OrderPageCursor(
              createdAt: pageOrders.last.createdAt,
              id: pageOrders.last.id,
            ),
    );
  }

  @override
  Future<void> updateOrderStatus({
    required String orderId,
    required OrderStatus newStatus,
    String? reason,
  }) async {
    statusUpdates.add(_StatusUpdate(orderId, newStatus, reason));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StatusUpdate {
  const _StatusUpdate(this.orderId, this.newStatus, this.reason);

  final String orderId;
  final OrderStatus newStatus;
  final String? reason;
}

class _FakeNotificationService implements NotificationService {
  @override
  Stream<List<NotificationModel>> watchAdminActivity() =>
      Stream.value(const []);

  @override
  Future<void> markActivityRead(String notificationId, String uid) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
