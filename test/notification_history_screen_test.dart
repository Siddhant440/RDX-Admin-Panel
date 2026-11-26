import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/models/notification_model.dart';
import 'package:rdx_admin/providers/notification_provider.dart';
import 'package:rdx_admin/screens/notifications/notification_history_screen.dart';
import 'package:rdx_admin/services/notification_service.dart';

void main() {
  testWidgets('date presets filter history and all time restores older items',
      (tester) async {
    final today = DateTime.now();
    final provider = NotificationProvider(
      _HistoryNotificationService([
        _broadcast('Today', today),
        _broadcast('Eight days ago', today.subtract(const Duration(days: 8))),
        _broadcast('Twelve days ago', today.subtract(const Duration(days: 12))),
      ]),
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

    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Eight days ago'), findsNothing);

    await tester.tap(find.text('Last 7 Days'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Last 10 Days'));
    await tester.pumpAndSettle();

    expect(find.text('Eight days ago'), findsOneWidget);
    expect(find.text('Twelve days ago'), findsNothing);

    await tester.tap(find.text('Last 10 Days'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All Time'));
    await tester.pumpAndSettle();

    expect(find.text('Twelve days ago'), findsOneWidget);
  });

  testWidgets('custom range opens a date range picker', (tester) async {
    tester.view.physicalSize = const Size(1366, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final provider = NotificationProvider(_HistoryNotificationService([]));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationProvider.overrideWith((ref) => provider),
        ],
        child: const MaterialApp(home: NotificationHistoryScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Last 7 Days'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Custom Date Range'));
    await tester.pumpAndSettle();

    expect(find.text('Select notification date range'), findsOneWidget);
    final pickerRect = tester.getRect(find.byType(DateRangePickerDialog));
    expect(pickerRect.width, lessThan(800));
    expect(pickerRect.height, lessThan(600));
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

class _HistoryNotificationService implements NotificationService {
  _HistoryNotificationService(this.notifications);

  final List<NotificationModel> notifications;

  @override
  Future<List<NotificationModel>> fetchHistory() async => notifications;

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
  Future<void> sendBroadcast(NotificationModel notification) async {}

  @override
  Future<void> scheduleBroadcast(
    NotificationModel notification,
    DateTime scheduledAt,
  ) async {}
}
