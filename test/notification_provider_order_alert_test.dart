import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/models/notification_model.dart';
import 'package:rdx_admin/models/order_model.dart';
import 'package:rdx_admin/providers/notification_provider.dart';
import 'package:rdx_admin/providers/order_providers.dart';
import 'package:rdx_admin/services/notification_service.dart';
import 'package:rdx_admin/services/order_service.dart';
import 'package:rdx_admin/widgets/dialogs/notification_toast_overlay.dart';

void main() {
  testWidgets('new app order opens a blocking centered dialog with a timer',
      (tester) async {
    final provider = NotificationProvider(_FakeNotificationService());
    final notification = NotificationModel(
      id: 'notification-1',
      title: 'New app order',
      message: 'A new order was placed.',
      audience: NotificationAudience.admin,
      createdAt: DateTime.now(),
      category: 'order',
      sourceId: 'order-1',
      orderDecisionExpiresAt: DateTime.now().add(const Duration(minutes: 5)),
    );
    provider.incomingActivity.add(notification);
    provider.incomingOrders['order-1'] = OrderModel(
      id: 'order-1',
      customerName: 'Alex Morgan',
      customerPhone: '+1 555 0100',
      deliveryAddress: '12 Market Street',
      status: OrderStatus.pending,
      total: 25,
      createdAt: DateTime.now(),
      items: const [
        OrderItemModel(name: 'Chicken Burger', quantity: 2, price: 12.5),
      ],
      orderSource: OrderSource.app,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [notificationProvider.overrideWith((ref) => provider)],
        child: const MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [NotificationToastOverlay(bottomInset: 0)],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Accept'), findsOneWidget);
    expect(find.text('Reject'), findsOneWidget);
    expect(find.text('Alex Morgan'), findsOneWidget);
    expect(find.text('+1 555 0100'), findsOneWidget);
    expect(find.text('12 Market Street'), findsOneWidget);
    expect(find.text('2 x Chicken Burger'), findsOneWidget);
    expect(find.byTooltip('Dismiss notification'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text &&
            RegExp(r'^(5:00|4:5[0-9])$').hasMatch(widget.data ?? ''),
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('new-order-modal-barrier')),
      findsOneWidget,
    );
    expect(
      tester
          .getCenter(find.byKey(const ValueKey('new-order-decision-dialog')))
          .dy,
      closeTo(
          tester.view.physicalSize.height / tester.view.devicePixelRatio / 2,
          1),
    );

    await tester.tapAt(const Offset(4, 4));
    await tester.pump();
    expect(find.byKey(const ValueKey('new-order-decision-dialog')),
        findsOneWidget);
    await tester.pump(const Duration(seconds: 9));
    expect(provider.incomingActivity, contains(notification));
  });

  testWidgets('order decision dialog closes when the server deadline expires',
      (tester) async {
    final provider = NotificationProvider(_FakeNotificationService());
    provider.incomingActivity.add(
      NotificationModel(
        id: 'notification-expiring',
        title: 'New app order',
        message: 'A new order was placed.',
        audience: NotificationAudience.admin,
        createdAt: DateTime.now(),
        category: 'order',
        sourceId: 'order-expiring',
        orderDecisionExpiresAt:
            DateTime.now().subtract(const Duration(seconds: 1)),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [notificationProvider.overrideWith((ref) => provider)],
        child: const MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [NotificationToastOverlay(bottomInset: 0)],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
        find.byKey(const ValueKey('new-order-decision-dialog')), findsNothing);
    expect(provider.incomingActivity, isEmpty);
  });

  testWidgets('shows the progress indicator on the selected order action',
      (tester) async {
    for (final accept in [false, true]) {
      final orderService = _FakeOrderService()
        ..actionCompletion = Completer<void>();
      final provider = NotificationProvider(_FakeNotificationService());
      provider.incomingActivity.add(
        NotificationModel(
          id: 'notification-${accept ? 'accept' : 'reject'}',
          title: 'New app order',
          message: 'A new order was placed.',
          audience: NotificationAudience.admin,
          createdAt: DateTime.now(),
          category: 'order',
          sourceId: 'order-1',
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          key: ValueKey('order-action-$accept'),
          overrides: [
            notificationProvider.overrideWith((ref) => provider),
            orderServiceProvider.overrideWithValue(orderService),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: Stack(
                children: [NotificationToastOverlay(bottomInset: 0)],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final label = accept ? 'Accept' : 'Reject';
      await tester.tap(find.text(label));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        find.byIcon(accept ? Icons.close : Icons.check),
        findsOneWidget,
      );
      expect(
        find.byIcon(accept ? Icons.check : Icons.close),
        findsNothing,
      );
      expect(
        orderService.updatedStatus,
        accept ? OrderStatus.preparing : OrderStatus.cancelled,
      );

      orderService.actionCompletion!.complete();
      await tester.pumpAndSettle();
    }

    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'network failure explains the issue and lets the admin continue working',
    (tester) async {
      final provider = NotificationProvider(_FakeNotificationService());
      final notification = NotificationModel(
        id: 'notification-offline',
        title: 'New app order',
        message: 'A new order was placed.',
        audience: NotificationAudience.admin,
        createdAt: DateTime.now(),
        category: 'order',
        sourceId: 'order-offline',
      );
      provider
        ..activity.add(notification)
        ..incomingActivity.add(notification);
      final orderService = _FakeOrderService()
        ..actionError = FirebaseFunctionsException(
          code: 'unavailable',
          message: 'backend connection details',
        );
      var createActionTaps = 0;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            notificationProvider.overrideWith((ref) => provider),
            orderServiceProvider.overrideWithValue(orderService),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Stack(
                children: [
                  Center(
                    child: ElevatedButton(
                      key: const ValueKey('create-action'),
                      onPressed: () => createActionTaps++,
                      child: const Text('Create new'),
                    ),
                  ),
                  const NotificationToastOverlay(bottomInset: 0),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Accept'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Unable to reach the service. Check your connection and try again.',
        ),
        findsOneWidget,
      );
      expect(find.text('Continue working offline'), findsOneWidget);

      await tester.tap(find.text('Continue working offline'));
      await tester.pumpAndSettle();

      expect(
          find.byKey(const ValueKey('new-order-modal-barrier')), findsNothing);
      expect(provider.activity, contains(notification));
      expect(provider.incomingActivity, isEmpty);
      await tester.tap(find.byKey(const ValueKey('create-action')));
      expect(createActionTaps, 1);
    },
  );

  testWidgets(
    'rings until the five-minute order decision deadline',
    (tester) async {
      final notificationService = _FakeNotificationService();
      final orderService = _FakeOrderService();
      var soundPlays = 0;
      var soundStops = 0;
      final provider = NotificationProvider(
        notificationService,
        orderServiceFactory: () => orderService,
        playOrderAlert: () async => soundPlays++,
        stopOrderAlert: () async => soundStops++,
      );
      final notification = NotificationModel(
        id: 'notification-1',
        title: 'New app order',
        message: 'A new order was placed.',
        audience: NotificationAudience.admin,
        createdAt: DateTime.now(),
        category: 'order',
        sourceId: 'order-1',
      );
      final pendingOrder = OrderModel(
        id: 'order-1',
        customerName: 'Customer',
        customerPhone: '',
        deliveryAddress: '',
        status: OrderStatus.pending,
        total: 10,
        createdAt: DateTime.now(),
        items: const [],
        orderSource: OrderSource.app,
      );

      provider.watchAdminActivity('admin-1');
      notificationService.activity.add(const []);
      notificationService.activity.add([notification]);
      await tester.pump();

      expect(soundPlays, 1);

      final paidNotification = NotificationModel(
        id: notification.id,
        title: notification.title,
        message: 'Payment received via Online (UPI/Card).',
        audience: notification.audience,
        createdAt: notification.createdAt,
        category: notification.category,
        sourceId: notification.sourceId,
        orderDecisionExpiresAt: notification.orderDecisionDeadline,
      );
      notificationService.activity.add([paidNotification]);
      await tester.pump();
      expect(
          provider.incomingActivity.single.message, paidNotification.message);

      orderService.orders.add(pendingOrder);
      await tester.pump();

      expect(provider.incomingActivity, contains(paidNotification));
      expect(provider.incomingOrders['order-1'], pendingOrder);

      await tester.pump(const Duration(minutes: 4, seconds: 59));
      expect(provider.incomingActivity, contains(paidNotification));
      expect(soundStops, 0);

      await tester.pump(const Duration(seconds: 1));
      expect(provider.incomingActivity, isEmpty);
      expect(soundStops, 1);

      provider.dispose();
      await notificationService.activity.close();
      await orderService.orders.close();
    },
  );

  testWidgets('retries order ringtone playback once after startup failure',
      (tester) async {
    final notificationService = _FakeNotificationService();
    final orderService = _FakeOrderService();
    var playAttempts = 0;
    var reportedErrors = 0;
    final previousErrorHandler = FlutterError.onError;
    FlutterError.onError = (_) => reportedErrors++;
    final provider = NotificationProvider(
      notificationService,
      orderServiceFactory: () => orderService,
      playOrderAlert: () async {
        playAttempts++;
        if (playAttempts == 1) throw StateError('Audio startup failed.');
      },
      stopOrderAlert: () async {},
    );

    try {
      provider.watchAdminActivity('admin-1');
      notificationService.activity.add(const []);
      notificationService.activity.add([
        NotificationModel(
          id: 'notification-retry',
          title: 'New app order',
          message: 'A new order was placed.',
          audience: NotificationAudience.admin,
          createdAt: DateTime.now(),
          category: 'order',
          sourceId: 'order-retry',
        ),
      ]);
      await tester.pump();

      expect(playAttempts, 1);
      expect(reportedErrors, 1);

      await tester.pump(const Duration(milliseconds: 300));
      expect(playAttempts, 2);
    } finally {
      provider.dispose();
      await notificationService.activity.close();
      await orderService.orders.close();
      FlutterError.onError = previousErrorHandler;
    }
  });

  testWidgets('stops ringing when the order is accepted or rejected',
      (tester) async {
    for (final resolvedStatus in [
      OrderStatus.preparing,
      OrderStatus.cancelled,
    ]) {
      final notificationService = _FakeNotificationService();
      final orderService = _FakeOrderService();
      var soundStops = 0;
      final provider = NotificationProvider(
        notificationService,
        orderServiceFactory: () => orderService,
        playOrderAlert: () async {},
        stopOrderAlert: () async => soundStops++,
      );
      final notification = NotificationModel(
        id: 'notification-${resolvedStatus.name}',
        title: 'New app order',
        message: 'A new order was placed.',
        audience: NotificationAudience.admin,
        createdAt: DateTime.now(),
        category: 'order',
        sourceId: 'order-${resolvedStatus.name}',
      );
      final pendingOrder = OrderModel(
        id: notification.sourceId!,
        customerName: 'Customer',
        customerPhone: '',
        deliveryAddress: '',
        status: OrderStatus.pending,
        total: 10,
        createdAt: DateTime.now(),
        items: const [],
        orderSource: OrderSource.app,
      );

      provider.watchAdminActivity('admin-1');
      notificationService.activity.add(const []);
      notificationService.activity.add([notification]);
      orderService.orders.add(pendingOrder);
      await tester.pump();

      orderService.orders.add(pendingOrder.copyWith(status: resolvedStatus));
      await tester.pump();

      expect(provider.incomingActivity, isEmpty);
      expect(soundStops, 1);

      provider.dispose();
      await notificationService.activity.close();
      await orderService.orders.close();
    }
  });
}

class _FakeNotificationService implements NotificationService {
  final StreamController<List<NotificationModel>> activity =
      StreamController<List<NotificationModel>>.broadcast(sync: true);

  @override
  Stream<List<NotificationModel>> watchAdminActivity() => activity.stream;

  @override
  Future<void> markActivityRead(String notificationId, String uid) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeOrderService implements OrderService {
  final StreamController<OrderModel?> orders =
      StreamController<OrderModel?>.broadcast(sync: true);
  Completer<void>? actionCompletion;
  Object? actionError;
  OrderStatus? updatedStatus;

  @override
  Stream<OrderModel?> watchOrderById(String orderId) => orders.stream;

  @override
  Future<void> updateOrderStatus({
    required String orderId,
    required OrderStatus newStatus,
    String? reason,
  }) async {
    updatedStatus = newStatus;
    if (actionError != null) throw actionError!;
    await actionCompletion?.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
