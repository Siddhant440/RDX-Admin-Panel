import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/core/router/app_router.dart';
import 'package:rdx_admin/models/notification_model.dart';
import 'package:rdx_admin/screens/notifications/notification_activity_screen.dart';
import 'package:rdx_admin/widgets/dialogs/notification_details_dialog.dart';

void main() {
  final notification = NotificationModel(
    id: 'order-1',
    title: 'Order placed successfully',
    message:
        'Shubhnesh placed order ORD-20261120-1234567890. Total: Rs. 134.00.',
    audience: NotificationAudience.admin,
    createdAt: DateTime.utc(2026, 11, 20, 18, 30),
    category: 'order',
    sourceId: 'ORD-20261120-1234567890',
  );

  testWidgets('notification details fit a phone-sized viewport',
      (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NotificationDetailsDialog(notification: notification),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(notification.title), findsOneWidget);
    expect(find.text(notification.sourceId!), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('notification details fit a desktop-sized viewport',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NotificationDetailsDialog(notification: notification),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(notification.title), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('notification categories navigate to their source records',
      (tester) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    RouteSettings? lastRoute;

    for (final (category, expectedRoute) in [
      ('order', AppRoutes.orderDetail),
      ('payment', AppRoutes.orderDetail),
      ('refund', AppRoutes.orderDetail),
      ('support', AppRoutes.supportRequestDetail),
    ]) {
      final notification = NotificationModel(
        id: 'event-$category',
        title: 'Activity',
        message: 'Activity message',
        audience: NotificationAudience.admin,
        createdAt: DateTime.utc(2026),
        category: category,
        sourceId: 'source-$category',
      );

      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigatorKey,
          onGenerateRoute: (settings) {
            lastRoute = settings;
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => Scaffold(
                body: Text(settings.name ?? 'No destination'),
              ),
            );
          },
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () =>
                    openNotificationDestination(context, notification),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(lastRoute?.name, expectedRoute);
      expect(lastRoute?.arguments, 'source-$category');
      navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('notifications without a destination retain their detail dialog',
      (tester) async {
    final notificationWithoutSource = NotificationModel(
      id: 'announcement',
      title: 'Announcement',
      message: 'A general update.',
      audience: NotificationAudience.admin,
      createdAt: DateTime.utc(2026),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => openNotificationDestination(
                context,
                notificationWithoutSource,
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text(notificationWithoutSource.title), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
  });

  testWidgets('activity card shows unread icon and total without order ID',
      (tester) async {
    final orderNotification = NotificationModel(
      id: 'order-card',
      title: 'Order placed successfully',
      message: 'A customer placed an order. Total: Rs. 134.00.',
      audience: NotificationAudience.admin,
      createdAt: DateTime.utc(2026, 11, 20, 18, 30),
      category: 'order',
      sourceId: 'ORD-123',
      orderTotal: 134,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: NotificationActivityCard(
              notification: orderNotification,
              isRead: false,
              onTap: () {},
            ),
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.mark_email_unread_rounded), findsNothing);
    final cardRect = tester.getRect(find.byType(NotificationActivityCard));
    final unreadDotRect =
        tester.getRect(find.byKey(const ValueKey('unread-activity-indicator')));
    expect(unreadDotRect.width, lessThanOrEqualTo(10));
    expect(cardRect.right - unreadDotRect.right, lessThan(40));
    expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
    expect(find.text('Total: Rs. 134.00'), findsOneWidget);
    expect(find.textContaining('ORD-123'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('activity card moves an existing message total to its footer',
      (tester) async {
    final oldOrderNotification = NotificationModel(
      id: 'legacy-order-card',
      title: 'Order placed successfully',
      message: 'A customer placed an order. Total: Rs. 1,234.50.',
      audience: NotificationAudience.admin,
      createdAt: DateTime.utc(2026, 11, 20, 18, 30),
      category: 'order',
      sourceId: 'ORD-456',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: NotificationActivityCard(
              notification: oldOrderNotification,
              isRead: true,
              onTap: () {},
            ),
          ),
        ),
      ),
    );

    expect(find.text('A customer placed an order.'), findsOneWidget);
    expect(find.text('Total: Rs. 1234.50'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('unread-activity-indicator')),
      findsNothing,
    );
    expect(find.textContaining('ORD-456'), findsNothing);
  });
}
