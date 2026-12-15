import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/core/store/order_screen_cache.dart';
import 'package:rdx_admin/core/router/app_router.dart';
import 'package:rdx_admin/models/notification_model.dart';
import 'package:rdx_admin/models/order_model.dart';
import 'package:rdx_admin/models/order_page.dart';
import 'package:rdx_admin/providers/live_orders_provider.dart';
import 'package:rdx_admin/screens/order/order_details_screen.dart';
import 'package:rdx_admin/services/order_service.dart';
import 'package:rdx_admin/widgets/dialogs/notification_details_dialog.dart';

void main() {
  testWidgets('unpaid POS order keeps the serve action available',
      (tester) async {
    final order = OrderModel(
      id: 'unpaid-pos-order',
      customerName: 'Unpaid Customer',
      customerPhone: '',
      deliveryAddress: '',
      status: OrderStatus.ready,
      total: 250,
      createdAt: DateTime(2026, 12, 1),
      items: const [
        OrderItemModel(name: 'Test dish', quantity: 1, price: 250),
      ],
      orderType: OrderType.takeaway,
      paymentStatus: PaymentStatus.unpaid,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          orderDetailProvider(order.id).overrideWith(
            (ref) => Stream<OrderModel?>.value(order),
          ),
        ],
        child: DefaultAssetBundle(
          bundle: _ReceiptLogoAssetBundle(),
          child: MaterialApp(
            home: OrderDetailsScreen(orderId: order.id),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Mark served'), findsOneWidget);
    expect(
        find.textContaining('Complete payment before marking'), findsNothing);
  });

  testWidgets('paid orders do not show a total due', (tester) async {
    final order = OrderModel(
      id: 'paid-order-1',
      customerName: 'Paid Customer',
      customerPhone: '',
      deliveryAddress: '',
      status: OrderStatus.preparing,
      total: 250,
      createdAt: DateTime(2026, 12, 1),
      items: const [
        OrderItemModel(name: 'Test dish', quantity: 1, price: 250),
      ],
      orderType: OrderType.takeaway,
      paymentStatus: PaymentStatus.paid,
      paymentMethod: PaymentMethod.cash,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          orderDetailProvider(order.id).overrideWith(
            (ref) => Stream<OrderModel?>.value(order),
          ),
        ],
        child: DefaultAssetBundle(
          bundle: _ReceiptLogoAssetBundle(),
          child: MaterialApp(
            home: OrderDetailsScreen(orderId: order.id),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Total due'), findsNothing);
    expect(find.text('Payment completed'), findsOneWidget);
    expect(find.text('Order actions'), findsOneWidget);
    expect(find.text('Ready'), findsOneWidget);
    expect(find.text('Served'), findsOneWidget);
    expect(find.text('Out for delivery'), findsNothing);
    expect(find.text('Delivered'), findsNothing);
    expect(find.text('Mark ready'), findsOneWidget);

    final actionButtonRects = ['Terminate', 'Edit', 'Mark ready'].map((label) {
      final buttonFinder = find.ancestor(
        of: find.text(label),
        matching: find.byWidgetPredicate(
          (widget) => widget is ButtonStyleButton,
        ),
      );
      return tester.getRect(buttonFinder);
    }).toList();
    expect(
        actionButtonRects[0].width, closeTo(actionButtonRects[1].width, 0.01));
    expect(
        actionButtonRects[0].width, closeTo(actionButtonRects[2].width, 0.01));
    expect(actionButtonRects[0].left, lessThan(actionButtonRects[1].left));
    expect(actionButtonRects[1].left, lessThan(actionButtonRects[2].left));
  });

  testWidgets('cancelled orders show a centered status instead of the flow',
      (tester) async {
    final order = OrderModel(
      id: 'cancelled-order-1',
      customerName: 'Cancelled Customer',
      customerPhone: '',
      deliveryAddress: '',
      status: OrderStatus.cancelled,
      total: 250,
      createdAt: DateTime(2026, 12, 1),
      items: const [
        OrderItemModel(name: 'Test dish', quantity: 1, price: 250),
      ],
      customerId: 'customer-1',
      cancelledBy: 'admin-1',
      orderType: OrderType.takeaway,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          orderDetailProvider(order.id).overrideWith(
            (ref) => Stream<OrderModel?>.value(order),
          ),
        ],
        child: DefaultAssetBundle(
          bundle: _ReceiptLogoAssetBundle(),
          child: MaterialApp(
            home: OrderDetailsScreen(orderId: order.id),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final statusArea = find.byKey(const ValueKey('cancelled-order-status'));
    expect(statusArea, findsOneWidget);
    expect(find.text('You have terminated this order.'), findsOneWidget);
    expect(
      tester.getCenter(find.text('You have terminated this order.')).dx,
      closeTo(tester.getCenter(statusArea).dx, 0.1),
    );
    expect(find.text('Preparing'), findsNothing);
    expect(find.text('Ready'), findsNothing);
    expect(find.text('Served'), findsNothing);
    expect(find.text('Terminate'), findsNothing);
  });

  testWidgets('cancelled app orders identify when the user cancelled them',
      (tester) async {
    final order = OrderModel.fromJson({
      'id': 'user-cancelled-order-1',
      'customer_name': 'Cancelled Customer',
      'status': 'cancelled',
      'total': 250,
      'items': [
        {'name': 'Test dish', 'quantity': 1, 'price': 250},
      ],
      'customer_id': 'customer-1',
      'cancelled_by': 'customer-1',
      'order_type': 'takeaway',
      'order_source': 'app',
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          orderDetailProvider(order.id).overrideWith(
            (ref) => Stream<OrderModel?>.value(order),
          ),
        ],
        child: DefaultAssetBundle(
          bundle: _ReceiptLogoAssetBundle(),
          child: MaterialApp(
            home: OrderDetailsScreen(orderId: order.id),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Order has been cancelled by the user.'), findsOneWidget);
  });

  testWidgets('order activity opens read-only details with live orders link',
      (tester) async {
    final order = OrderModel(
      id: 'order-activity-1',
      customerName: 'Activity Customer',
      customerPhone: '',
      deliveryAddress: '',
      status: OrderStatus.pending,
      total: 250,
      createdAt: DateTime(2026, 12, 1),
      items: const [
        OrderItemModel(name: 'Test dish', quantity: 1, price: 250),
      ],
      orderType: OrderType.takeaway,
    );
    final notification = NotificationModel(
      id: 'order-event-1',
      title: 'New order',
      message: 'A new order was placed.',
      audience: NotificationAudience.admin,
      createdAt: DateTime(2026, 12, 1),
      category: 'order',
      sourceId: order.id,
    );
    final provider = LiveOrdersProvider(
      _FakeOrderService(),
      screenCache: _TestOrderScreenCache(),
    );
    await provider.load();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          liveOrdersProvider.overrideWith((ref) => provider),
          orderDetailProvider(order.id).overrideWith(
            (ref) => Stream<OrderModel?>.value(order),
          ),
        ],
        child: DefaultAssetBundle(
          bundle: _ReceiptLogoAssetBundle(),
          child: MaterialApp(
            onGenerateRoute: AppRoutes.generateRoute,
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () =>
                      openNotificationDestination(context, notification),
                  child: const Text('Open order activity'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open order activity'));
    await tester.pumpAndSettle();

    expect(find.text('Service & customer'), findsOneWidget);
    expect(find.text('Receipt'), findsOneWidget);
    expect(find.text('Billing summary'), findsOneWidget);
    expect(find.text('Order actions'), findsOneWidget);
    expect(find.text('1× Test dish'), findsNWidgets(2));
    expect(find.text('Payment'), findsNothing);
    expect(find.text('Pay Now'), findsNothing);
    expect(find.text('Terminate'), findsNothing);
    expect(find.text('Start Preparing'), findsNothing);
    final openLiveOrders = find.byKey(const ValueKey('open-live-orders'));
    expect(openLiveOrders, findsOneWidget);
    await tester.ensureVisible(openLiveOrders);
    await tester.tap(openLiveOrders);
    await tester.pumpAndSettle();
    expect(
      find.text('Track orders and create orders for customers'),
      findsOneWidget,
    );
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
  @override
  Future<int> countOrders({
    required List<OrderStatus> statuses,
    OrderSource? source,
    PaymentStatus? paymentStatus,
  }) async =>
      0;

  @override
  Stream<List<OrderModel>> watchLiveOrders({OrderSource? source}) =>
      Stream.value(const []);

  @override
  Stream<OrderPage> watchOrderPage({
    required List<OrderStatus> statuses,
    required OrderSource source,
    PaymentStatus? paymentStatus,
  }) =>
      Stream.value(const OrderPage(orders: [], hasMore: false));

  @override
  Future<OrderPage> fetchOrderPage({
    required List<OrderStatus> statuses,
    required OrderSource source,
    required OrderPageCursor cursor,
    PaymentStatus? paymentStatus,
  }) async =>
      const OrderPage(orders: [], hasMore: false);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
