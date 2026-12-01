import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/core/router/app_router.dart';
import 'package:rdx_admin/models/notification_model.dart';
import 'package:rdx_admin/models/order_model.dart';
import 'package:rdx_admin/providers/live_orders_provider.dart';
import 'package:rdx_admin/screens/order/order_details_screen.dart';
import 'package:rdx_admin/services/order_service.dart';
import 'package:rdx_admin/widgets/dialogs/notification_details_dialog.dart';

void main() {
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

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          liveOrdersProvider.overrideWith(
            (ref) => LiveOrdersProvider(_FakeOrderService()),
          ),
          orderDetailProvider(order.id).overrideWith(
            (ref) => Stream<OrderModel?>.value(order),
          ),
        ],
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
    );

    await tester.tap(find.text('Open order activity'));
    await tester.pumpAndSettle();

    expect(find.text('Service & customer'), findsOneWidget);
    expect(find.text('Order items'), findsOneWidget);
    expect(find.text('Test dish'), findsOneWidget);
    expect(find.text('Workflow'), findsNothing);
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

class _FakeOrderService implements OrderService {
  @override
  Stream<List<OrderModel>> watchLiveOrders({OrderSource? source}) =>
      Stream.value(const []);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
