import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/core/store/notification_history_cache.dart';
import 'package:rdx_admin/models/notification_model.dart';
import 'package:rdx_admin/providers/notification_provider.dart';
import 'package:rdx_admin/screens/notifications/notification_history_screen.dart';
import 'package:rdx_admin/services/notification_service.dart';

void main() {
  testWidgets('all time is the default and date presets filter history',
      (tester) async {
    final today = DateTime.now();
    final provider = NotificationProvider(
      _HistoryNotificationService([
        _broadcast('Today', today),
        _broadcast('Eight days ago', today.subtract(const Duration(days: 8))),
        _broadcast('Twelve days ago', today.subtract(const Duration(days: 12))),
        _broadcast('Forty days ago', today.subtract(const Duration(days: 40))),
      ]),
      historyCache: _MemoryNotificationHistoryCache(),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationProvider.overrideWith((ref) => provider),
        ],
        child: const MaterialApp(home: NotificationHistoryScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('All Time'), findsOneWidget);
    expect(find.text('Twelve days ago'), findsOneWidget);
    expect(find.text('Forty days ago'), findsOneWidget);

    await tester.tap(find.text('All Time'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Last 7 Days'));
    await tester.pumpAndSettle();

    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Eight days ago'), findsNothing);
    expect(find.text('Twelve days ago'), findsNothing);

    await tester.tap(find.text('Last 7 Days'));
    await tester.pumpAndSettle();
    expect(find.text('Last 10 Days'), findsNothing);
    await tester.tap(find.text('Last 30 Days'));
    await tester.pumpAndSettle();

    expect(find.text('Eight days ago'), findsOneWidget);
    expect(find.text('Twelve days ago'), findsOneWidget);
    expect(find.text('Forty days ago'), findsNothing);

    await tester.tap(find.text('Last 30 Days'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All Time'));
    await tester.pumpAndSettle();

    expect(find.text('Twelve days ago'), findsOneWidget);
    expect(find.text('Forty days ago'), findsOneWidget);
  });

  testWidgets('date range dropdown shows selected dates without input mode',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final provider = NotificationProvider(
      _HistoryNotificationService([]),
      historyCache: _MemoryNotificationHistoryCache(),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationProvider.overrideWith((ref) => provider),
        ],
        child: const MaterialApp(home: NotificationHistoryScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('All Time'), findsOneWidget);
    await tester.tap(find.text('All Time'));
    await tester.pumpAndSettle();
    expect(find.text('Custom Date Range'), findsNothing);
    await tester.tap(find.text('Last 7 Days'));
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey('notification-history-date-range-button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(
        const ValueKey('notification-history-start-date-picker'),
      ),
    );
    await tester.pumpAndSettle();

    final datePicker = find.byType(DatePickerDialog);
    expect(datePicker, findsOneWidget);
    expect(find.byIcon(Icons.edit_outlined), findsNothing);
    final today = DateTime.now();
    final todayLabel = '${today.day}/${today.month}/${today.year}';
    await tester.tap(
      find
          .descendant(
            of: find.byType(CalendarDatePicker),
            matching: find.text('${today.day}'),
          )
          .last,
    );
    await tester.tap(
      find.descendant(of: datePicker, matching: find.text('OK')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Select date range'), findsOneWidget);

    final dateRangeButton =
        find.byKey(const ValueKey('notification-history-date-range-button'));
    final buttonLabel = find.descendant(
      of: dateRangeButton,
      matching: find.byType(Text),
    );
    expect(tester.widget<Text>(buttonLabel).data, todayLabel);

    await tester.tap(
      find.byKey(
        const ValueKey('notification-history-end-date-picker'),
      ),
    );
    await tester.pumpAndSettle();

    final endDatePicker = find.byType(DatePickerDialog);
    expect(find.byIcon(Icons.edit_outlined), findsNothing);
    await tester.tap(
      find
          .descendant(
            of: find.byType(CalendarDatePicker),
            matching: find.text('${today.day}'),
          )
          .last,
    );
    await tester.tap(
      find.descendant(of: endDatePicker, matching: find.text('OK')),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(buttonLabel).data,
      '$todayLabel - $todayLabel',
    );
    expect(find.text('Select date range'), findsNothing);
  });

  testWidgets('start date filters one day until an end date is selected',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final twoDaysAgo = today.subtract(const Duration(days: 2));
    final provider = NotificationProvider(
      _HistoryNotificationService([
        _broadcast('Two days ago', twoDaysAgo),
        _broadcast('Yesterday', yesterday),
        _broadcast('Today', today),
      ]),
      historyCache: _MemoryNotificationHistoryCache(),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationProvider.overrideWith((ref) => provider),
        ],
        child: const MaterialApp(home: NotificationHistoryScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey('notification-history-date-range-button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(
        const ValueKey('notification-history-start-date-picker'),
      ),
    );
    await tester.pumpAndSettle();
    await _selectDateInOpenPicker(
      tester,
      initialDate: today,
      selectedDate: yesterday,
    );
    await tester.tap(
      find.descendant(
        of: find.byType(DatePickerDialog),
        matching: find.text('OK'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Yesterday'), findsOneWidget);
    expect(find.text('Two days ago'), findsNothing);
    expect(find.text('Today'), findsNothing);

    await tester.tap(
      find.byKey(
        const ValueKey('notification-history-end-date-picker'),
      ),
    );
    await tester.pumpAndSettle();
    await _selectDateInOpenPicker(
      tester,
      initialDate: yesterday,
      selectedDate: today,
    );
    await tester.tap(
      find.descendant(
        of: find.byType(DatePickerDialog),
        matching: find.text('OK'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Yesterday'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Two days ago'), findsNothing);
    expect(find.text('Select date range'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('history shows sent cards only and has no status dropdown',
      (tester) async {
    final now = DateTime.now();
    final service = _HistoryNotificationService([
      _scheduledBroadcast(),
      NotificationModel(
        id: 'failed-1',
        title: 'Failed notification',
        message: 'A failed notification should not be listed.',
        audience: NotificationAudience.allApp,
        createdAt: now,
        scheduled: false,
        source: 'admin',
        deliveryStatus: 'failed',
      ),
      NotificationModel(
        id: 'sent-1',
        title: 'Sent notification',
        message: 'The full sent message appears in history.',
        audience: NotificationAudience.allApp,
        createdAt: now,
        sentAt: now,
        source: 'admin',
      ),
    ]);
    final provider = NotificationProvider(
      service,
      historyCache: _MemoryNotificationHistoryCache(),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationProvider.overrideWith((ref) => provider),
        ],
        child: const MaterialApp(home: NotificationHistoryScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('The full sent message appears in history.'),
      findsOneWidget,
    );
    expect(
      find.text('The complete scheduled message is visible in history.'),
      findsNothing,
    );
    expect(
      find.text('A failed notification should not be listed.'),
      findsNothing,
    );
    expect(find.text('All Statuses'), findsNothing);

    await tester.tap(
      find.byKey(const ValueKey('history-notification-sent-1')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Reuse Notification'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('resend-history-notification')),
      findsOneWidget,
    );
    final scheduleButtonRect = tester.getRect(
      find.byKey(const ValueKey('schedule-history-notification')),
    );
    final resendButtonRect = tester.getRect(
      find.byKey(const ValueKey('resend-history-notification')),
    );
    expect(resendButtonRect.width, closeTo(scheduleButtonRect.width, 0.1));
    expect(resendButtonRect.height, closeTo(scheduleButtonRect.height, 0.1));
    expect(resendButtonRect.top, scheduleButtonRect.top);
    final composeCardRect = tester.getRect(
      find.byKey(const ValueKey('notification-resend-compose-card')),
    );
    expect(resendButtonRect.right, lessThanOrEqualTo(composeCardRect.right));
    expect(
      resendButtonRect.right,
      greaterThanOrEqualTo(composeCardRect.right - 24),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('resending a sent history card creates a new notification',
      (tester) async {
    final now = DateTime.now();
    final sent = NotificationModel(
      id: 'sent-1',
      title: 'Original title',
      message: 'The full sent message is available to reuse.',
      audience: NotificationAudience.allApp,
      createdAt: now,
      sentAt: now,
      scheduled: true,
      source: 'admin',
      deliveryStatus: 'sent',
    );
    final service = _HistoryNotificationService([sent]);
    final provider = NotificationProvider(
      service,
      historyCache: _MemoryNotificationHistoryCache(),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationProvider.overrideWith((ref) => provider),
        ],
        child: const MaterialApp(home: NotificationHistoryScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey('history-notification-sent-1')),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('The full sent message is available to reuse.'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Resending creates a new notification.'),
      findsOneWidget,
    );

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Reused title');
    await tester.enterText(fields.at(1), 'Reused message');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('resend-history-notification')));
    await tester.pumpAndSettle();

    expect(service.notifications, hasLength(2));
    expect(service.notifications.first.id, 'sent-1');
    expect(service.notifications.first.title, 'Original title');
    expect(
      service.notifications.first.message,
      'The full sent message is available to reuse.',
    );
    expect(service.notifications.last.id, isNot('sent-1'));
    expect(service.notifications.last.title, 'Reused title');
    expect(service.notifications.last.message, 'Reused message');
    expect(service.notifications.last.scheduled, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('scheduling a sent history card creates a new queued record',
      (tester) async {
    final now = DateTime.now();
    final sent = NotificationModel(
      id: 'sent-to-schedule',
      title: 'Original title',
      message: 'Original sent message',
      audience: NotificationAudience.allApp,
      createdAt: now,
      sentAt: now,
      scheduled: true,
      source: 'admin',
      deliveryStatus: 'sent',
    );
    final service = _HistoryNotificationService([sent]);
    final provider = NotificationProvider(
      service,
      historyCache: _MemoryNotificationHistoryCache(),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationProvider.overrideWith((ref) => provider),
        ],
        child: const MaterialApp(home: NotificationHistoryScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('history-notification-sent-to-schedule')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('schedule-history-notification')),
    );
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

    expect(service.notifications, hasLength(2));
    expect(service.notifications.first.id, 'sent-to-schedule');
    expect(service.notifications.first.title, 'Original title');
    expect(service.notifications.last.id, isNot('sent-to-schedule'));
    expect(service.notifications.last.title, 'Original title');
    expect(service.notifications.last.message, 'Original sent message');
    expect(service.notifications.last.scheduled, isTrue);
    expect(service.notifications.last.scheduledAt!.isAfter(DateTime.now()),
        isTrue);
    expect(tester.takeException(), isNull);
  });
}

NotificationModel _broadcast(String title, DateTime date) {
  return NotificationModel(
    id: title,
    title: title,
    message: 'Test message',
    audience: NotificationAudience.allApp,
    createdAt: date,
    sentAt: date,
    source: 'admin',
  );
}

Future<void> _selectDateInOpenPicker(
  WidgetTester tester, {
  required DateTime initialDate,
  required DateTime selectedDate,
}) async {
  final initialMonth = DateTime(initialDate.year, initialDate.month);
  final selectedMonth = DateTime(selectedDate.year, selectedDate.month);
  final monthDifference = (selectedMonth.year - initialMonth.year) * 12 +
      selectedMonth.month -
      initialMonth.month;

  if (monthDifference < 0) {
    for (var month = 0; month < -monthDifference; month++) {
      await tester.tap(
        find.descendant(
          of: find.byType(CalendarDatePicker),
          matching: find.byIcon(Icons.chevron_left),
        ),
      );
      await tester.pumpAndSettle();
    }
  } else if (monthDifference > 0) {
    for (var month = 0; month < monthDifference; month++) {
      await tester.tap(
        find.descendant(
          of: find.byType(CalendarDatePicker),
          matching: find.byIcon(Icons.chevron_right),
        ),
      );
      await tester.pumpAndSettle();
    }
  }

  await tester.tap(
    find
        .descendant(
          of: find.byType(CalendarDatePicker),
          matching: find.text('${selectedDate.day}'),
        )
        .last,
  );
  await tester.pumpAndSettle();
}

class _HistoryNotificationService implements NotificationService {
  _HistoryNotificationService(this.notifications);

  final List<NotificationModel> notifications;

  @override
  Future<List<NotificationModel>> fetchHistory() async => notifications;

  @override
  Future<NotificationHistoryPage> fetchHistoryPage({
    required NotificationHistoryCursor? cursor,
    int limit = 5,
  }) async {
    final sorted = notifications.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final cursorIndex = cursor == null
        ? -1
        : sorted
            .indexWhere((notification) => notification.id == cursor.documentId);
    final start = cursorIndex < 0 ? 0 : cursorIndex + 1;
    final page = sorted.skip(start).take(limit).toList(growable: false);
    final last = page.isEmpty ? null : page.last;
    return NotificationHistoryPage(
      notifications: page,
      nextCursor: last == null
          ? cursor
          : NotificationHistoryCursor(
              createdAt: last.createdAt,
              documentId: last.id,
            ),
      hasMore: start + page.length < sorted.length,
    );
  }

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
  Future<void> sendBroadcast(NotificationModel notification) async {
    notifications.add(notification);
  }

  @override
  Future<void> scheduleBroadcast(
    NotificationModel notification,
    DateTime scheduledAt,
  ) async {
    notifications.add(notification);
  }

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

class _MemoryNotificationHistoryCache extends NotificationHistoryCache {
  @override
  Future<Map<String, dynamic>?> read() async => null;

  @override
  Future<void> write(Map<String, dynamic> snapshot) async {}
}

NotificationModel _scheduledBroadcast() {
  final now = DateTime.now();
  return NotificationModel(
    id: 'scheduled-1',
    title: 'Scheduled title',
    message: 'The complete scheduled message is visible in history.',
    audience: NotificationAudience.allApp,
    createdAt: now,
    scheduledAt: now.add(const Duration(days: 1)),
    scheduled: true,
    source: 'admin',
    deliveryStatus: 'scheduled',
  );
}
