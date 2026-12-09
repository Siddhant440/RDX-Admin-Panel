import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/core/router/app_router.dart';
import 'package:rdx_admin/models/notification_model.dart';
import 'package:rdx_admin/providers/notification_provider.dart';
import 'package:rdx_admin/screens/notifications/notification_activity_screen.dart';
import 'package:rdx_admin/screens/notifications/notification_screen.dart';
import 'package:rdx_admin/services/notification_service.dart';
import 'package:rdx_admin/widgets/dialogs/notification_details_dialog.dart';
import 'package:rdx_admin/widgets/dialogs/rdx_delete_dialog.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_header.dart';
import 'package:rdx_admin/widgets/reusable_widgets/stat_card.dart';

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

  testWidgets('back-button header title scales with screen height',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Future<double> titleSizeFor(Size size) async {
      tester.view.physicalSize = size;
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: RdxHeader(
              title: 'Business activity',
              showBackButton: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return tester
          .widget<Text>(find.text('Business activity'))
          .style!
          .fontSize!;
    }

    final desktopTitleSize = await titleSizeFor(const Size(1366, 900));
    final compactTitleSize = await titleSizeFor(const Size(390, 600));

    expect(compactTitleSize, lessThan(desktopTitleSize));
    expect(tester.takeException(), isNull);
  });

  testWidgets('header can show a subtitle below title with back button',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: RdxHeader(
            title: 'Rewards',
            subtitle: 'Points by order total · referrals · activity',
            showBackButton: true,
            showSubtitleWithBackButton: true,
          ),
        ),
      ),
    );

    expect(
      find.text('Points by order total · referrals · activity'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('View all action text style scales with screen height',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Future<double> viewAllTextSizeFor(Size size) async {
      tester.view.physicalSize = size;
      final provider = NotificationProvider(_ActivityNotificationService());
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            notificationProvider.overrideWith((ref) => provider),
          ],
          child: const MaterialApp(home: NotificationScreen()),
        ),
      );
      await tester.pumpAndSettle();

      final buttonFinder = find.ancestor(
        of: find.text('View all'),
        matching: find.byType(TextButton),
      );
      final textStyle =
          tester.widget<TextButton>(buttonFinder).style!.textStyle!.resolve({});
      return textStyle!.fontSize!;
    }

    final desktopTextSize = await viewAllTextSizeFor(const Size(1366, 900));
    final compactTextSize = await viewAllTextSizeFor(const Size(390, 600));

    expect(compactTextSize, lessThan(desktopTextSize));
    expect(tester.takeException(), isNull);
  });

  testWidgets('broadcast stat cards stay aligned in a row on small screens',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final provider = NotificationProvider(_ActivityNotificationService());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationProvider.overrideWith((ref) => provider),
        ],
        child: const MaterialApp(home: NotificationScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final cards = find.byType(StatCard);
    expect(cards, findsNWidgets(3));
    final rects = [
      tester.getRect(cards.at(0)),
      tester.getRect(cards.at(1)),
      tester.getRect(cards.at(2)),
    ];

    for (final card in tester.widgetList<StatCard>(cards)) {
      expect(card.showBottomBorder, isFalse);
    }
    expect(rects[0].top, closeTo(rects[1].top, 0.1));
    expect(rects[1].top, closeTo(rects[2].top, 0.1));
    expect(rects[0].left, lessThan(rects[1].left));
    expect(rects[1].left, lessThan(rects[2].left));
    expect(tester.takeException(), isNull);
  });

  testWidgets('compose hides schedule and queue entry points while disabled',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final provider = NotificationProvider(_ActivityNotificationService());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationProvider.overrideWith((ref) => provider),
        ],
        child: const MaterialApp(home: NotificationScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Schedule'), findsNothing);
    expect(find.textContaining('Queue ('), findsNothing);
    expect(
      find.byKey(const ValueKey('notification-queue-button')),
      findsNothing,
    );
    expect(find.text('Schedule Notification'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('compose places related section before title and message',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final provider = NotificationProvider(_ActivityNotificationService());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationProvider.overrideWith((ref) => provider),
        ],
        child: const MaterialApp(home: NotificationScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final relatedSectionY =
        tester.getTopLeft(find.text('Related section *')).dy;
    final titleY = tester.getTopLeft(find.text('Notification Title')).dy;
    final messageY = tester.getTopLeft(find.text('Message Content')).dy;

    expect(relatedSectionY, lessThan(titleY));
    expect(titleY, lessThan(messageY));
    expect(tester.takeException(), isNull);
  });

  testWidgets('broadcast actions require a non-blank title and message',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final provider = NotificationProvider(_ActivityNotificationService());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationProvider.overrideWith((ref) => provider),
        ],
        child: const MaterialApp(home: NotificationScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    final sendButton = find.ancestor(
      of: find.text('Send Now'),
      matching: find.byType(ElevatedButton),
    );

    void expectActionsDisabled() {
      expect(tester.widget<ElevatedButton>(sendButton).onPressed, isNull);
    }

    void expectActionsEnabled() {
      expect(tester.widget<ElevatedButton>(sendButton).onPressed, isNotNull);
    }

    expectActionsDisabled();

    await tester.enterText(fields.at(0), '   ');
    await tester.enterText(fields.at(1), 'A message');
    await tester.pump();
    expectActionsDisabled();

    await tester.enterText(fields.at(0), 'A title');
    await tester.pump();
    expectActionsEnabled();

    await tester.enterText(fields.at(1), '  ');
    await tester.pump();
    expectActionsDisabled();
    expect(tester.takeException(), isNull);
  });

  testWidgets('send button retains its width while the broadcast loads',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = _ActivityNotificationService()
      ..sendBroadcastCompleter = Completer<void>();
    final provider = NotificationProvider(service);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationProvider.overrideWith((ref) => provider),
        ],
        child: const MaterialApp(home: NotificationScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Broadcast title');
    await tester.enterText(fields.at(1), 'Broadcast message');
    await tester.pump();

    final sendButton = find.byKey(
      const ValueKey('broadcast-send-now-button'),
    );
    final initialWidth = tester.getSize(sendButton).width;
    await tester.ensureVisible(find.text('Send Now'));
    await tester.tap(find.text('Send Now'));
    await tester.pump();

    expect(provider.isLoading, isTrue);
    expect(tester.getSize(sendButton).width, closeTo(initialWidth, 0.1));

    service.sendBroadcastCompleter!.complete();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('recent business activity renders notification card tiles',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final provider = NotificationProvider(_ActivityNotificationService())
      ..activity = [
        _activity('new-order', 'New app order', 'order'),
        _activity('payment', 'Payment received', 'payment'),
      ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationProvider.overrideWith((ref) => provider),
        ],
        child: const MaterialApp(home: NotificationScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NotificationActivityCard), findsNWidgets(2));
    expect(find.text('COMMUNICATION HUB'), findsNothing);
    expect(find.text('Broadcast System'), findsOneWidget);
    final activityPreview = tester.widget<Container>(
      find.byKey(const ValueKey('notification-recent-activity-preview')),
    );
    final previewPadding = activityPreview.padding! as EdgeInsets;
    expect(previewPadding.top, lessThan(previewPadding.left));
    final composeCard = tester.widget<Container>(
      find.byKey(const ValueKey('notification-compose-card')),
    );
    final composePadding = composeCard.padding! as EdgeInsets;
    expect(composePadding.left, previewPadding.left);
    expect(composePadding.right, previewPadding.right);
    expect(find.text('New app order'), findsOneWidget);
    expect(find.text('Payment received'), findsOneWidget);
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

  testWidgets('activity card omits price and order ID', (tester) async {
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
    expect(find.textContaining('Rs.'), findsNothing);
    expect(find.text('Order'), findsNothing);
    expect(find.text('20/11/2026 6:30 PM'), findsOneWidget);
    expect(find.byIcon(Icons.access_time_rounded), findsNothing);
    expect(find.textContaining('ORD-123'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('activity card removes an embedded message price',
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
    expect(find.textContaining('Rs.'), findsNothing);
    expect(
      find.byKey(const ValueKey('unread-activity-indicator')),
      findsNothing,
    );
    expect(find.textContaining('ORD-456'), findsNothing);
  });

  testWidgets('business activity groups events into four sections',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final provider = NotificationProvider(_ActivityNotificationService())
      ..activity = [
        _activity('new-order', 'New app order', 'order'),
        _activity('order-status', 'Order status updated', 'order'),
        _activity('payment', 'Payment received', 'payment'),
        _activity('refund', 'Refund processed', 'refund'),
        _activity('support', 'New support request', 'support'),
      ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationProvider.overrideWith((ref) => provider),
        ],
        child: const MaterialApp(home: NotificationActivityScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('New Orders'), findsOneWidget);
    expect(find.text('Order Status'), findsOneWidget);
    expect(find.text('Payment'), findsOneWidget);
    expect(find.text('Support'), findsOneWidget);
    expect(find.text('Total Notifications'), findsOneWidget);
    expect(find.text('Unread Notifications'), findsOneWidget);
    expect(find.text('Live activity'), findsNothing);
    expect(find.text('All activity'), findsNothing);
    expect(find.text('Payments'), findsNothing);
    expect(find.text('Refunds'), findsNothing);
    expect(find.text('New app order'), findsOneWidget);
    expect(find.text('Order status updated'), findsOneWidget);
    expect(find.text('Payment received'), findsOneWidget);
    expect(find.text('Refund processed'), findsOneWidget);
    expect(find.text('New support request'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('activity header always shows disabled action icons when empty',
      (tester) async {
    final provider = NotificationProvider(_ActivityNotificationService());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationProvider.overrideWith((ref) => provider),
        ],
        child: const MaterialApp(home: NotificationActivityScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final deleteAll = tester.widget<IconButton>(
      find.byKey(const ValueKey('activity-delete-all')),
    );
    final markAllRead = tester.widget<IconButton>(
      find.byKey(const ValueKey('activity-mark-all-read')),
    );

    expect(deleteAll.onPressed, isNull);
    expect(markAllRead.onPressed, isNull);
    expect(deleteAll.icon, isA<Icon>());
    expect(markAllRead.icon, isA<Icon>());
    expect(find.text('Delete all'), findsNothing);
    expect(find.text('Mark all read'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('business activity card menu deletes without confirmation',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = _ActivityNotificationService();
    final provider = NotificationProvider(service)
      ..activity = [
        _activity('new-order', 'New app order', 'order'),
        _activity('support', 'New support request', 'support'),
      ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationProvider.overrideWith((ref) => provider),
        ],
        child: const MaterialApp(home: NotificationActivityScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey('activity-notification-more-new-order')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(service.deletedActivityCalls, [
      <String>{'new-order'}
    ]);
    expect(provider.activity.map((item) => item.id), ['support']);
    expect(find.byType(RdxDeleteDialog), findsNothing);
  });

  testWidgets('business activity section deletion asks for confirmation',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = _ActivityNotificationService();
    final provider = NotificationProvider(service)
      ..activity = [
        _activity('payment', 'Payment received', 'payment'),
        _activity('refund', 'Refund processed', 'refund'),
        _activity('support', 'New support request', 'support'),
      ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationProvider.overrideWith((ref) => provider),
        ],
        child: const MaterialApp(home: NotificationActivityScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey('activity-section-more-Payment')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(
      find.text('Do you want to clear all the notifications of "Payment"?'),
      findsOneWidget,
    );
    expect(service.deletedActivityCalls, isEmpty);

    await tester.tap(find.text('Clear all'));
    await tester.pumpAndSettle();

    expect(
      service.deletedActivityCalls,
      [
        <String>{'payment', 'refund'}
      ],
    );
    expect(service.deletedSectionTitles, ['Payment']);
    expect(provider.activity.map((item) => item.id), ['support']);
  });

  testWidgets('delete all business activity asks for confirmation',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = _ActivityNotificationService();
    final provider = NotificationProvider(service)
      ..activity = [
        _activity('new-order', 'New app order', 'order'),
        _activity('support', 'New support request', 'support'),
      ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationProvider.overrideWith((ref) => provider),
        ],
        child: const MaterialApp(home: NotificationActivityScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final deleteAllButton = tester.widget<IconButton>(
      find.byKey(const ValueKey('activity-delete-all')),
    );
    final markAllReadButton = tester.widget<IconButton>(
      find.byKey(const ValueKey('activity-mark-all-read')),
    );
    final deleteColors = deleteAllButton.style!.foregroundColor!;
    final markColors = markAllReadButton.style!.foregroundColor!;
    expect(deleteColors.resolve({}), markColors.resolve({}));
    expect(
      deleteColors.resolve({WidgetState.disabled}),
      markColors.resolve({WidgetState.disabled}),
    );

    await tester.tap(find.byKey(const ValueKey('activity-delete-all')));
    await tester.pumpAndSettle();

    expect(deleteAllButton.onPressed, isNotNull);
    expect(find.text('Do you want to delete all the notifications?'),
        findsOneWidget);
    expect(service.deletedActivityCalls, isEmpty);

    await tester.tap(find.text('Delete all'));
    await tester.pumpAndSettle();

    expect(service.deletedActivityCalls, [null]);
    expect(provider.activity, isEmpty);
  });

  testWidgets('empty sections match a single notification card in height',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final provider = NotificationProvider(_ActivityNotificationService())
      ..activity = [_activity('new-order', 'New app order', 'order')];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationProvider.overrideWith((ref) => provider),
        ],
        child: const MaterialApp(home: NotificationActivityScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final emptySectionHeight = tester
        .getSize(find.byKey(const ValueKey('activity-section-Support')))
        .height;
    final oneCardSectionHeight = tester
        .getSize(find.byKey(const ValueKey('activity-section-New Orders')))
        .height;

    expect(emptySectionHeight, closeTo(oneCardSectionHeight, 4));
    expect(tester.takeException(), isNull);
  });

  testWidgets('long activity sections scroll within the available height',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final provider = NotificationProvider(_ActivityNotificationService())
      ..activity = [
        for (var index = 0; index < 12; index++)
          _activity('new-order-$index', 'New app order $index', 'order'),
      ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationProvider.overrideWith((ref) => provider),
        ],
        child: const MaterialApp(home: NotificationActivityScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final listScrollables = find.descendant(
      of: find.byKey(const ValueKey('activity-list-New Orders')),
      matching: find.byType(Scrollable),
    );
    final listScrollable = tester.state<ScrollableState>(listScrollables);

    expect(listScrollable.position.maxScrollExtent, greaterThan(0));
    expect(
      tester
          .getSize(find.byKey(const ValueKey('activity-section-New Orders')))
          .height,
      lessThan(900),
    );

    final listRect = tester.getRect(
      find.byKey(const ValueKey('activity-list-New Orders')),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: listRect.center);
    await mouse.moveTo(listRect.center);
    await tester.pumpAndSettle();
    await tester.sendEventToBinding(
      PointerScrollEvent(
        kind: PointerDeviceKind.mouse,
        device: 1,
        position: listRect.center,
        scrollDelta: const Offset(0, 180),
      ),
    );
    await tester.pumpAndSettle();

    expect(listScrollable.position.pixels, greaterThan(0));
    await mouse.removePointer();
    expect(tester.takeException(), isNull);
  });

  testWidgets('small activity sections scroll notifications horizontally',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final provider = NotificationProvider(_ActivityNotificationService())
      ..activity = [
        for (var index = 0; index < 3; index++)
          _activity('new-order-$index', 'New app order $index', 'order'),
      ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationProvider.overrideWith((ref) => provider),
        ],
        child: const MaterialApp(home: NotificationActivityScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final sectionList = find.byKey(
      const ValueKey('activity-horizontal-list-New Orders'),
    );
    final listScrollables = find.descendant(
      of: sectionList,
      matching: find.byType(Scrollable),
    );
    final listScrollable = tester.state<ScrollableState>(listScrollables);
    final scrollbar = tester.widget<Scrollbar>(
      find.byKey(
        const ValueKey('activity-horizontal-scrollbar-New Orders'),
      ),
    );

    expect(listScrollable.position.axis, Axis.horizontal);
    expect(listScrollable.position.maxScrollExtent, greaterThan(0));
    expect(scrollbar.thumbVisibility, isFalse);
    expect(scrollbar.trackVisibility, isFalse);
    await tester.drag(sectionList, const Offset(-240, 0));
    await tester.pumpAndSettle();
    expect(listScrollable.position.pixels, greaterThan(0));

    final listRect = tester.getRect(sectionList);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: listRect.center);
    await mouse.moveTo(listRect.center);
    await tester.pumpAndSettle();
    final hoveredScrollbar = tester.widget<Scrollbar>(
      find.byKey(
        const ValueKey('activity-horizontal-scrollbar-New Orders'),
      ),
    );
    expect(hoveredScrollbar.thumbVisibility, isTrue);
    expect(hoveredScrollbar.trackVisibility, isFalse);

    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    final hiddenScrollbar = tester.widget<Scrollbar>(
      find.byKey(
        const ValueKey('activity-horizontal-scrollbar-New Orders'),
      ),
    );
    expect(hiddenScrollbar.thumbVisibility, isFalse);
    await mouse.removePointer();
    expect(tester.takeException(), isNull);
  });

  testWidgets('narrow content in a wider window uses horizontal card lists',
      (tester) async {
    tester.view.physicalSize = const Size(1024, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final provider = NotificationProvider(_ActivityNotificationService())
      ..activity = [
        for (var index = 0; index < 3; index++)
          _activity('new-order-$index', 'New app order $index', 'order'),
      ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationProvider.overrideWith((ref) => provider),
        ],
        child: MaterialApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 800,
              height: 844,
              child: const NotificationActivityScreen(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final sectionList = find.byKey(
      const ValueKey('activity-horizontal-list-New Orders'),
    );
    final listScrollables = find.descendant(
      of: sectionList,
      matching: find.byType(Scrollable),
    );
    final listScrollable = tester.state<ScrollableState>(listScrollables);

    expect(listScrollable.position.axis, Axis.horizontal);
    expect(listScrollable.position.maxScrollExtent, greaterThan(0));

    final rect = tester.getRect(sectionList);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: rect.center);
    await mouse.moveTo(rect.center);
    await tester.sendEventToBinding(
      PointerScrollEvent(
        kind: PointerDeviceKind.mouse,
        device: 1,
        position: rect.center,
        scrollDelta: const Offset(0, 180),
      ),
    );
    await tester.pumpAndSettle();

    expect(listScrollable.position.pixels, greaterThan(0));
    await mouse.removePointer();
    expect(tester.takeException(), isNull);
  });
}

NotificationModel _activity(String id, String title, String category) {
  return NotificationModel(
    id: id,
    title: title,
    message: 'Activity message',
    audience: NotificationAudience.admin,
    createdAt: DateTime.utc(2026, 11, 20),
    category: category,
  );
}

class _ActivityNotificationService implements NotificationService {
  Completer<void>? sendBroadcastCompleter;
  final List<Set<String>?> deletedActivityCalls = [];
  final List<String?> deletedSectionTitles = [];

  @override
  Future<List<NotificationModel>> fetchHistory() async => const [];

  @override
  Future<NotificationHistoryPage> fetchHistoryPage({
    required NotificationHistoryCursor? cursor,
    int limit = 5,
  }) async =>
      const NotificationHistoryPage(
        notifications: [],
        nextCursor: null,
        hasMore: false,
      );

  @override
  Future<List<NotificationModel>> fetchAdminActivity() async => const [];

  @override
  Stream<List<NotificationModel>> watchAdminActivity() => const Stream.empty();

  @override
  Future<void> markActivityRead(String notificationId, String uid) async {}

  @override
  Future<void> markAllActivityRead(
    Iterable<String> notificationIds,
    String uid,
  ) async {}

  @override
  Future<void> deleteAdminActivity({
    Iterable<String>? notificationIds,
    String? sectionTitle,
  }) async {
    deletedActivityCalls.add(notificationIds?.toSet());
    deletedSectionTitles.add(sectionTitle);
  }

  @override
  Future<void> sendBroadcast(NotificationModel notification) async {
    final completer = sendBroadcastCompleter;
    if (completer != null) await completer.future;
  }

  @override
  Future<void> scheduleBroadcast(
    NotificationModel notification,
    DateTime scheduledAt,
  ) async {}

  @override
  Future<void> updateScheduledBroadcast({
    required String notificationId,
    required String title,
    required String message,
    required DateTime scheduledAt,
  }) async {}

  @override
  Future<void> deleteScheduledBroadcast(String notificationId) async {}

  @override
  Future<void> sendScheduledBroadcastNow({
    required String notificationId,
    required String title,
    required String message,
  }) async {}
}
