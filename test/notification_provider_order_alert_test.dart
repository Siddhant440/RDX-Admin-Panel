import 'dart:async';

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
    expect(find.byTooltip('Dismiss notification'), findsNothing);
    expect(find.text('5:00'), findsOneWidget);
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
    'keeps an app-order alert until a decision and stops ringing after three minutes',
    (tester) async {
      final notificationService = _FakeNotificationService();
      final orderService = _FakeOrderService();
      var soundPlays = 0;
      var soundStops = 0;
      final provider = NotificationProvider(
        notificationService,
        orderServiceFactory: () => orderService,
        playSound: () async => soundPlays++,
        stopSound: () async => soundStops++,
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
      orderService.orders.add(pendingOrder);
      await tester.pump();

      expect(provider.incomingActivity, contains(notification));
      expect(soundPlays, 1);

      await tester.pump(const Duration(minutes: 3));
      expect(provider.incomingActivity, contains(notification));
      expect(soundStops, greaterThan(0));

      orderService.orders.add(
        pendingOrder.copyWith(status: OrderStatus.preparing),
      );
      await tester.pump();
      expect(provider.incomingActivity, isEmpty);

      provider.dispose();
      await notificationService.activity.close();
      await orderService.orders.close();
    },
  );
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
  OrderStatus? updatedStatus;

  @override
  Stream<OrderModel?> watchOrderById(String orderId) => orders.stream;

  @override
  Future<void> updateOrderStatus({
    required String orderId,
    required OrderStatus newStatus,
    String? reason,
  }) {
    updatedStatus = newStatus;
    return actionCompletion?.future ?? Future<void>.value();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
