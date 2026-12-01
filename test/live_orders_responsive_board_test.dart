import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/models/order_model.dart';
import 'package:rdx_admin/providers/live_orders_provider.dart';
import 'package:rdx_admin/screens/order/live_orders_screen.dart';
import 'package:rdx_admin/screens/order/widgets/live_order_card.dart';
import 'package:rdx_admin/services/order_service.dart';

void main() {
  testWidgets(
      'small live-order sections scroll horizontally by touch and wheel',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpLiveOrders(tester, _orders(5));

    final section = find.byKey(
      const ValueKey('live-orders-section-LIVE ORDERS'),
    );
    expect(section, findsOneWidget);

    final list = find.byKey(
      const ValueKey('live-orders-row-list-LIVE ORDERS'),
    );
    final listRect = tester.getRect(list);
    final visibleOrderCards = [
      for (var index = 0; index < 5; index++)
        tester.getRect(find.byKey(ValueKey('order-$index'))),
    ].where((rect) => rect.left < listRect.right && rect.right > listRect.left);
    expect(visibleOrderCards.length, greaterThan(1));
    expect(
      tester.getSize(find.byKey(const ValueKey('order-0'))).width,
      lessThan(tester.getSize(section).width * 0.75),
    );

    final scrollables = find.descendant(
      of: list,
      matching: find.byType(Scrollable),
    );
    final scrollable = tester.state<ScrollableState>(scrollables);
    final scrollbar = tester.widget<Scrollbar>(
      find.byKey(
        const ValueKey('live-orders-row-scrollbar-LIVE ORDERS'),
      ),
    );

    expect(scrollable.position.axis, Axis.horizontal);
    expect(scrollable.position.maxScrollExtent, greaterThan(0));
    expect(scrollbar.thumbVisibility, isFalse);
    expect(scrollbar.trackVisibility, isFalse);

    await tester.drag(list, const Offset(-180, 0));
    await tester.pumpAndSettle();
    expect(scrollable.position.pixels, greaterThan(0));

    scrollable.position.jumpTo(0);
    final rect = tester.getRect(list);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: rect.center);
    await mouse.moveTo(rect.center);
    await tester.pumpAndSettle();

    final hoveredScrollbar = tester.widget<Scrollbar>(
      find.byKey(
        const ValueKey('live-orders-row-scrollbar-LIVE ORDERS'),
      ),
    );
    expect(hoveredScrollbar.thumbVisibility, isTrue);
    expect(hoveredScrollbar.trackVisibility, isFalse);

    await tester.sendEventToBinding(
      PointerScrollEvent(
        kind: PointerDeviceKind.mouse,
        device: 1,
        position: rect.center,
        scrollDelta: const Offset(0, 180),
      ),
    );
    await tester.pumpAndSettle();
    expect(scrollable.position.pixels, greaterThan(0));

    await mouse.removePointer();
    expect(tester.takeException(), isNull);
  });

  testWidgets('small empty section matches the order-card dimensions',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpLiveOrders(tester, _orders(1));

    final orderCard = find.byType(LiveOrderCard).first;
    final section = find.byKey(
      const ValueKey('live-orders-section-PREPARING'),
    );
    final emptyState = find.byKey(
      const ValueKey('live-orders-empty-PREPARING'),
    );
    expect(tester.getSize(emptyState).width,
        closeTo(tester.getSize(orderCard).width, 1));
    expect(
      tester.getSize(emptyState).height,
      closeTo(tester.getSize(orderCard).height, 16),
    );
    expect(
      tester.getRect(emptyState).center.dx,
      closeTo(tester.getRect(section).center.dx, 1),
    );
    expect(
      tester.getRect(find.text('No orders preparing')).center.dx,
      closeTo(tester.getRect(section).center.dx, 1),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('wide live-order sections keep vertically scrolling columns',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpLiveOrders(tester, _orders(8));

    final liveSection = find.byKey(
      const ValueKey('live-orders-section-LIVE ORDERS'),
    );
    expect(liveSection, findsOneWidget);
    expect(
      find.descendant(of: liveSection, matching: find.text('Live Orders')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('live-orders-section-PREPARING')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('live-orders-section-READY')),
      findsOneWidget,
    );

    final list = find.byKey(
      const ValueKey('live-orders-column-list-LIVE ORDERS'),
    );
    final scrollables = find.descendant(
      of: list,
      matching: find.byType(Scrollable),
    );
    final scrollable = tester.state<ScrollableState>(scrollables);

    expect(scrollable.position.axis, Axis.vertical);
    expect(scrollable.position.maxScrollExtent, greaterThan(0));
    expect(tester.takeException(), isNull);
  });
}

Future<void> _pumpLiveOrders(
  WidgetTester tester,
  List<OrderModel> orders,
) async {
  final provider = LiveOrdersProvider(_FakeOrderService(orders));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        liveOrdersProvider.overrideWith((ref) => provider),
      ],
      child: const MaterialApp(home: LiveOrdersScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

List<OrderModel> _orders(int count) => [
      for (var index = 0; index < count; index++)
        OrderModel(
          id: 'order-$index',
          customerName: 'Customer $index',
          customerPhone: '',
          deliveryAddress: '',
          status: OrderStatus.pending,
          total: 0,
          createdAt: DateTime(2026, 12, 1, 10, index),
          items: const [],
          orderSource: OrderSource.staff,
          paymentStatus: PaymentStatus.unpaid,
        ),
    ];

class _FakeOrderService implements OrderService {
  _FakeOrderService(this.orders);

  final List<OrderModel> orders;

  @override
  Stream<List<OrderModel>> watchLiveOrders({OrderSource? source}) {
    if (source == null) return Stream.value(orders);
    return Stream.value(
      orders.where((order) => order.orderSource == source).toList(),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
