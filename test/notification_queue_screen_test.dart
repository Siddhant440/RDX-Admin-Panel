import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/models/notification_model.dart';
import 'package:rdx_admin/providers/notification_provider.dart';
import 'package:rdx_admin/widgets/buttons/rdx_action_button.dart';
import 'package:rdx_admin/screens/notifications/notification_queue_screen.dart';
import 'package:rdx_admin/services/notification_service.dart';

void main() {
  testWidgets('queue shows full-message cards and scheduled editor',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = _QueueNotificationService([_scheduledBroadcast()]);
    final provider = NotificationProvider(service);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationProvider.overrideWith((ref) => provider),
        ],
        child: const MaterialApp(home: NotificationQueueScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    const message =
        'The full scheduled message appears on this queue card for editing.';
    expect(find.text(message), findsOneWidget);
    final scheduledAt = tester.getRect(
      find.byKey(
        const ValueKey('queued-notification-scheduled-at-queued-1'),
      ),
    );
    final createdAt = tester.getRect(
      find.byKey(
        const ValueKey('queued-notification-created-at-queued-1'),
      ),
    );
    expect(scheduledAt.top, createdAt.top);
    expect(createdAt.left - scheduledAt.right, lessThan(24));
    expect(
      find.descendant(
        of: find.byKey(
          const ValueKey('queued-notification-scheduled-at-queued-1'),
        ),
        matching: find.byIcon(Icons.schedule_outlined),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(
          const ValueKey('queued-notification-created-at-queued-1'),
        ),
        matching: find.byIcon(Icons.add_circle_outline),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Created at:'), findsOneWidget);
    await tester.tap(find.text(message));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final editor = find.byKey(const ValueKey('scheduled-notification-editor'));
    expect(
      find.descendant(
        of: editor,
        matching: find.text('Edit Notification'),
      ),
      findsOneWidget,
    );
    expect(find.text('Compose Notification'), findsNothing);
    expect(find.byKey(const ValueKey('delete-scheduled-notification')),
        findsOneWidget);
    expect(
        find.byKey(const ValueKey('reschedule-notification')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('send-scheduled-notification-now')),
      findsOneWidget,
    );

    final buttonRects = [
      tester
          .getRect(find.byKey(const ValueKey('delete-scheduled-notification'))),
      tester.getRect(find.byKey(const ValueKey('reschedule-notification'))),
      tester.getRect(
        find.byKey(const ValueKey('send-scheduled-notification-now')),
      ),
    ];
    final deleteButton = tester.widget<RdxActionButton>(
      find.byKey(const ValueKey('delete-scheduled-notification')),
    );
    final rescheduleButton = tester.widget<RdxActionButton>(
      find.byKey(const ValueKey('reschedule-notification')),
    );
    expect(deleteButton.textColor, isNull);
    expect(deleteButton.borderColor, isNull);
    expect(deleteButton.iconColor, isNull);
    expect(deleteButton.isPrimary, rescheduleButton.isPrimary);
    for (final rect in buttonRects.skip(1)) {
      expect(rect.width, closeTo(buttonRects.first.width, 0.1));
      expect(rect.height, closeTo(buttonRects.first.height, 0.1));
      expect(rect.top, buttonRects.first.top);
    }
    expect(
      buttonRects.last.right,
      closeTo(tester.getRect(editor).right - 17, 1.5),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('deleting a queued notification requires confirmation',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = _QueueNotificationService([_scheduledBroadcast()]);
    final provider = NotificationProvider(service)
      ..history = service.notifications;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationProvider.overrideWith((ref) => provider),
        ],
        child: const MaterialApp(home: NotificationQueueScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester
        .tap(find.byKey(const ValueKey('queued-notification-queued-1')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('delete-scheduled-notification')),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Are you sure you want to delete this notification? '
        'This action cannot be undone.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Delete Notification'));
    await tester.pumpAndSettle();

    expect(service.notifications, isEmpty);
    expect(find.text('No scheduled notifications'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('rescheduling saves edited content and the new time',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = _QueueNotificationService([_scheduledBroadcast()]);
    final provider = NotificationProvider(service)
      ..history = service.notifications;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationProvider.overrideWith((ref) => provider),
        ],
        child: const MaterialApp(home: NotificationQueueScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('queued-notification-queued-1')),
    );
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Updated scheduled title');
    await tester.enterText(fields.at(1), 'Updated scheduled message');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('reschedule-notification')));
    await tester.pumpAndSettle();

    final datePicker = find.byType(DatePickerDialog);
    await tester.tap(
      find.descendant(of: datePicker, matching: find.text('OK')),
    );
    await tester.pumpAndSettle();

    final timePicker = find.byType(TimePickerDialog);
    await tester.tap(
      find.descendant(of: timePicker, matching: find.text('OK')),
    );
    await tester.pumpAndSettle();

    expect(service.notifications.single.title, 'Updated scheduled title');
    expect(service.notifications.single.message, 'Updated scheduled message');
    expect(service.notifications.single.updatedAt, isNotNull);
    expect(
      service.notifications.single.scheduledAt!.isAfter(DateTime.now()),
      isTrue,
    );
    expect(find.textContaining('Scheduled for:'), findsOneWidget);
    expect(
      find.byKey(
        const ValueKey('queued-notification-updated-at-queued-1'),
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(
        const ValueKey('queued-notification-created-at-queued-1'),
      ),
      findsNothing,
    );
    expect(find.textContaining('Last updated at:'), findsOneWidget);
    final scheduledRect = tester.getRect(
      find.byKey(
        const ValueKey('queued-notification-scheduled-at-queued-1'),
      ),
    );
    final updatedRect = tester.getRect(
      find.byKey(
        const ValueKey('queued-notification-updated-at-queued-1'),
      ),
    );
    expect(scheduledRect.top, updatedRect.top);
    expect(updatedRect.left - scheduledRect.right, lessThan(24));
    expect(
      find.descendant(
        of: find.byKey(
          const ValueKey('queued-notification-updated-at-queued-1'),
        ),
        matching: find.byIcon(Icons.update_outlined),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('send now sends the edited queued notification', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = _QueueNotificationService([_scheduledBroadcast()]);
    final provider = NotificationProvider(service)
      ..history = service.notifications;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationProvider.overrideWith((ref) => provider),
        ],
        child: const MaterialApp(home: NotificationQueueScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('queued-notification-queued-1')),
    );
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Send this edited title');
    await tester.enterText(fields.at(1), 'Send this edited message');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(
      const ValueKey('send-scheduled-notification-now'),
    ));
    await tester.pumpAndSettle();

    expect(service.sendNowCalls, 1);
    expect(service.notifications.single.title, 'Send this edited title');
    expect(service.notifications.single.message, 'Send this edited message');
    expect(service.notifications.single.scheduled, isFalse);
    expect(find.text('No scheduled notifications'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

NotificationModel _scheduledBroadcast() {
  return NotificationModel(
    id: 'queued-1',
    title: 'Scheduled title',
    message:
        'The full scheduled message appears on this queue card for editing.',
    audience: NotificationAudience.allApp,
    createdAt: DateTime.now(),
    scheduledAt: DateTime.now().add(const Duration(days: 1)),
    scheduled: true,
    category: 'broadcast',
    source: 'admin',
    deliveryStatus: 'scheduled',
  );
}

class _QueueNotificationService implements NotificationService {
  _QueueNotificationService(this.notifications);

  final List<NotificationModel> notifications;
  int sendNowCalls = 0;

  @override
  Future<List<NotificationModel>> fetchHistory() async => notifications;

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
  }) async {}

  @override
  Future<void> sendBroadcast(NotificationModel notification) async {}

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
  }) async {
    final index = notifications.indexWhere(
      (notification) => notification.id == notificationId,
    );
    final current = notifications[index];
    notifications[index] = NotificationModel(
      id: current.id,
      title: title.trim(),
      message: message.trim(),
      audience: current.audience,
      createdAt: current.createdAt,
      updatedAt: DateTime.now(),
      scheduledAt: scheduledAt,
      recipientCount: current.recipientCount,
      scheduled: true,
      category: current.category,
      sourceId: current.sourceId,
      orderTotal: current.orderTotal,
      deliveryStatus: 'scheduled',
      source: current.source,
      readBy: current.readBy,
    );
  }

  @override
  Future<void> deleteScheduledBroadcast(String notificationId) async {
    notifications
        .removeWhere((notification) => notification.id == notificationId);
  }

  @override
  Future<void> sendScheduledBroadcastNow({
    required String notificationId,
    required String title,
    required String message,
  }) async {
    sendNowCalls++;
    final index = notifications.indexWhere(
      (notification) => notification.id == notificationId,
    );
    final current = notifications[index];
    notifications[index] = NotificationModel(
      id: current.id,
      title: title.trim(),
      message: message.trim(),
      audience: current.audience,
      createdAt: current.createdAt,
      sentAt: DateTime.now(),
      recipientCount: current.recipientCount,
      scheduled: false,
      category: current.category,
      sourceId: current.sourceId,
      orderTotal: current.orderTotal,
      deliveryStatus: 'sent',
      source: current.source,
      readBy: current.readBy,
    );
  }
}
