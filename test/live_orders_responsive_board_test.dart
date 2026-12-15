import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/core/store/order_screen_cache.dart';
import 'package:rdx_admin/models/order_model.dart';
import 'package:rdx_admin/models/order_page.dart';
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
      const ValueKey('live-orders-section-PREPARING'),
    );
    expect(section, findsOneWidget);

    final list = find.byKey(
      const ValueKey('live-orders-row-list-PREPARING'),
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
        const ValueKey('live-orders-row-scrollbar-PREPARING'),
      ),
    );

    expect(scrollable.position.axis, Axis.horizontal);
    expect(scrollable.position.maxScrollExtent, greaterThan(0));
    expect(scrollbar.thumbVisibility, isFalse);
    expect(scrollbar.trackVisibility, isFalse);

    await tester.drag(list, const Offset(-180, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(scrollable.position.pixels, greaterThan(0));

    scrollable.position.jumpTo(0);
    final rect = tester.getRect(list);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: rect.center);
    await mouse.moveTo(rect.center);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final hoveredScrollbar = tester.widget<Scrollbar>(
      find.byKey(
        const ValueKey('live-orders-row-scrollbar-PREPARING'),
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
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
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

    await _pumpLiveOrders(tester, [
      _order(
        id: 'served-order',
        customerName: 'Served Customer',
        customerPhone: '',
        status: OrderStatus.delivered,
      ),
    ]);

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

  testWidgets('narrow search and source switch fit responsively',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpLiveOrders(tester, _orders(1));

    expect(
      tester.getSize(find.byKey(const ValueKey('live-orders-search'))).width,
      greaterThan(130),
    );
    expect(
      tester
          .getSize(find.byKey(const ValueKey('live-orders-source-switch')))
          .width,
      lessThan(150),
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
      const ValueKey('live-orders-section-PREPARING'),
    );
    expect(liveSection, findsOneWidget);
    expect(
      find.descendant(of: liveSection, matching: find.text('Preparing')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('live-orders-section-PREPARING')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('live-orders-section-SERVED')),
      findsOneWidget,
    );

    final list = find.byKey(
      const ValueKey('live-orders-column-list-PREPARING'),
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

  testWidgets('three live-order states keep four-column card sizing',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpLiveOrders(tester, _orders(1));

    final preparing = tester.getRect(
      find.byKey(const ValueKey('live-orders-section-PREPARING')),
    );
    final served = tester.getRect(
      find.byKey(const ValueKey('live-orders-section-SERVED')),
    );
    final cancelled = tester.getRect(
      find.byKey(const ValueKey('live-orders-section-CANCELLED')),
    );
    final columnGap = served.left - preparing.right;
    final availableWidth = tester.view.physicalSize.width - 2 * preparing.left;

    expect(
      preparing.width,
      closeTo((availableWidth - 3 * columnGap) / 4, 1),
    );
    expect(served.width, closeTo(preparing.width, 1));
    expect(cancelled.width, closeTo(preparing.width, 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'desktop search fills the space before right-aligned status chips',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpLiveOrders(tester, _orders(1));

    expect(
      tester
          .getSize(find.byKey(const ValueKey('live-orders-source-switch')))
          .width,
      greaterThan(150),
    );
    expect(
        tester.getSize(find.byKey(const ValueKey('live-orders-search'))).width,
        greaterThan(340));
    expect(
      tester
          .getRect(
            find.ancestor(
              of: find.text('Cancelled').first,
              matching: find.byType(InkWell),
            ),
          )
          .right,
      closeTo(1366 - 32, 1),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('filtered status keeps the original board column width',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpLiveOrders(tester, _orders(4));

    final preparingSection = find.byKey(
      const ValueKey('live-orders-section-PREPARING'),
    );
    final originalWidth = tester.getSize(preparingSection).width;

    await tester.tap(find.text('Preparing').first);
    await tester.pumpAndSettle();

    expect(tester.getSize(preparingSection).width, closeTo(originalWidth, 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('search matches order ID, customer name, and phone in its state',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final matchingOrder = _order(
      id: 'ORDER-12345',
      customerName: 'Mina Search',
      customerPhone: '+1 (555) 010-2020',
      status: OrderStatus.pending,
      tableNumber: 'T-12',
    );
    await _pumpLiveOrders(tester, [
      matchingOrder,
      _order(
        id: 'OTHER-PREPARING',
        customerName: 'Different Customer',
        customerPhone: '5550103030',
        status: OrderStatus.preparing,
      ),
    ]);

    final searchField = find.descendant(
      of: find.byKey(const ValueKey('live-orders-search')),
      matching: find.byType(TextField),
    );
    await tester.enterText(searchField, 'ORDER-12345');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('ORDER-12345')), findsOneWidget);
    expect(find.byKey(const ValueKey('OTHER-PREPARING')), findsNothing);
    for (final section in [
      'PREPARING',
      'SERVED',
      'CANCELLED',
    ]) {
      expect(
          find.byKey(ValueKey('live-orders-section-$section')), findsOneWidget);
    }

    await tester.enterText(searchField, 'Mina Search');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ORDER-12345')), findsOneWidget);

    await tester.enterText(searchField, '5550102020');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ORDER-12345')), findsOneWidget);

    await tester.enterText(searchField, 'T-12');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ORDER-12345')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('search for a cancelled order shows only the cancelled state',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpLiveOrders(tester, [
      _order(
        id: 'CANCELLED-12345',
        customerName: 'Cancelled Customer',
        customerPhone: '5550104040',
        status: OrderStatus.cancelled,
      ),
      _order(
        id: 'ACTIVE-12345',
        customerName: 'Active Customer',
        customerPhone: '5550105050',
        status: OrderStatus.pending,
      ),
    ]);

    final searchField = find.descendant(
      of: find.byKey(const ValueKey('live-orders-search')),
      matching: find.byType(TextField),
    );
    await tester.enterText(searchField, 'CANCELLED-12345');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('live-orders-section-CANCELLED')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('CANCELLED-12345')), findsOneWidget);
    expect(find.byKey(const ValueKey('ACTIVE-12345')), findsNothing);
    expect(
      find.byKey(const ValueKey('live-orders-section-PREPARING')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('live-orders-section-PREPARING')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('live POS board includes preparing, served, and cancelled states',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpLiveOrders(tester, [
      _order(
        id: 'POS-CANCELLED',
        customerName: 'Cancelled POS Customer',
        customerPhone: '',
        status: OrderStatus.cancelled,
      ),
      _order(
        id: 'POS-LIVE',
        customerName: 'Live POS Customer',
        customerPhone: '',
        status: OrderStatus.pending,
      ),
    ]);

    for (final section in [
      'PREPARING',
      'SERVED',
      'CANCELLED',
    ]) {
      expect(
          find.byKey(ValueKey('live-orders-section-$section')), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('POS-CANCELLED')), findsOneWidget);
    expect(find.byKey(const ValueKey('POS-LIVE')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cancelled section menu clears its cancelled orders',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = _FakeOrderService([
      _order(
        id: 'POS-CANCELLED',
        customerName: 'Cancelled POS Customer',
        customerPhone: '',
        status: OrderStatus.cancelled,
      ),
      _order(
        id: 'POS-LIVE',
        customerName: 'Live POS Customer',
        customerPhone: '',
        status: OrderStatus.pending,
      ),
    ]);
    final provider = LiveOrdersProvider(
      service,
      screenCache: _TestOrderScreenCache(),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          liveOrdersProvider.overrideWith((ref) => provider),
        ],
        child: const MaterialApp(home: LiveOrdersScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final moreButton =
        find.byKey(const ValueKey('cancelled-orders-section-more'));
    await tester.ensureVisible(moreButton);
    await tester.tap(moreButton);
    await tester.pumpAndSettle();
    expect(find.text('Delete'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(
      find.text(
          'Do you want to delete all cancelled orders from this section?'),
      findsOneWidget,
    );
    expect(service.orders, hasLength(2));
    await tester.tap(find.text('Delete all'));
    await tester.pumpAndSettle();

    expect(service.orders.map((order) => order.id), ['POS-LIVE']);
    expect(provider.orderById('POS-CANCELLED'), isNull);
    expect(provider.orderById('POS-LIVE'), isNotNull);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _pumpLiveOrders(
  WidgetTester tester,
  List<OrderModel> orders,
) async {
  final provider = LiveOrdersProvider(
    _FakeOrderService(orders),
    screenCache: _TestOrderScreenCache(),
  );
  await provider.load();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        liveOrdersProvider.overrideWith((ref) => provider),
      ],
      child: const MaterialApp(home: LiveOrdersScreen()),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -500));
  await tester.pump();
  expect(provider.isLoading, isFalse);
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

OrderModel _order({
  required String id,
  required String customerName,
  required String customerPhone,
  required OrderStatus status,
  String? tableNumber,
}) =>
    OrderModel(
      id: id,
      customerName: customerName,
      customerPhone: customerPhone,
      deliveryAddress: '',
      status: status,
      total: 0,
      createdAt: DateTime(2026, 12, 1),
      items: const [],
      tableNumber: tableNumber,
      orderSource: OrderSource.staff,
      paymentStatus: PaymentStatus.unpaid,
    );

class _FakeOrderService implements OrderService {
  _FakeOrderService(this.orders);

  final List<OrderModel> orders;

  @override
  Future<Set<String>> deleteCancelledOrders({
    required OrderSource source,
  }) async {
    final deletedIds = orders
        .where(
          (order) =>
              order.status == OrderStatus.cancelled &&
              order.orderSource == source,
        )
        .map((order) => order.id)
        .toSet();
    orders.removeWhere((order) => deletedIds.contains(order.id));
    return deletedIds;
  }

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
  Stream<List<OrderModel>> watchLiveOrders({OrderSource? source}) {
    if (source == null) return Stream.value(orders);
    return Stream.value(
      orders.where((order) => order.orderSource == source).toList(),
    );
  }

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
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
