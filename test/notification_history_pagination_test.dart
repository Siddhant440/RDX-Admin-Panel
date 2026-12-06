import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/core/store/notification_history_cache.dart';
import 'package:rdx_admin/models/notification_model.dart';
import 'package:rdx_admin/providers/notification_provider.dart';
import 'package:rdx_admin/screens/notifications/notification_history_screen.dart';
import 'package:rdx_admin/services/notification_service.dart';

void main() {
  testWidgets('load more appends five cards without replacing the first page',
      (tester) async {
    final service = _PaginatedNotificationService(_notifications(12));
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

    expect(find.text('Notification 12'), findsOneWidget);
    expect(find.text('Notification 8'), findsOneWidget);
    expect(find.text('Notification 7'), findsNothing);
    expect(find.text('Load more'), findsOneWidget);

    await tester.ensureVisible(find.text('Load more'));
    await tester.tap(find.text('Load more'));
    await tester.pumpAndSettle();

    expect(find.text('Notification 12'), findsOneWidget);
    expect(find.text('Notification 8'), findsOneWidget);
    expect(find.text('Notification 7'), findsOneWidget);
    expect(provider.paginatedHistory, hasLength(10));
  });

  test('loaded pages are restored from cache when refresh is unavailable',
      () async {
    final cache = _MemoryNotificationHistoryCache();
    final provider = NotificationProvider(
      _PaginatedNotificationService(_notifications(12)),
      historyCache: cache,
    );

    await provider.loadHistory();
    await provider.loadMoreHistory();
    expect(provider.paginatedHistory, hasLength(10));
    expect((cache.snapshot!['notifications'] as List), hasLength(10));

    final offlineProvider = NotificationProvider(
      _PaginatedNotificationService(const [], failRequests: true),
      historyCache: cache,
    );
    await offlineProvider.loadHistory();

    expect(offlineProvider.paginatedHistory, hasLength(10));
    expect(offlineProvider.paginatedHistory.first.title, 'Notification 12');
    expect(offlineProvider.historyHasMore, isTrue);
    expect(offlineProvider.historyErrorMessage, isNotNull);
  });
}

List<NotificationModel> _notifications(int count) {
  final now = DateTime.now();
  return List.generate(count, (index) {
    final number = count - index;
    final createdAt = now.subtract(Duration(minutes: index));
    return NotificationModel(
      id: 'notification-$number',
      title: 'Notification $number',
      message: 'Message $number',
      audience: NotificationAudience.allApp,
      createdAt: createdAt,
      sentAt: createdAt,
      source: 'admin',
      deliveryStatus: 'sent',
    );
  });
}

class _MemoryNotificationHistoryCache extends NotificationHistoryCache {
  Map<String, dynamic>? snapshot;

  @override
  Future<Map<String, dynamic>?> read() async {
    final value = snapshot;
    if (value == null) return null;
    return Map<String, dynamic>.from(jsonDecode(jsonEncode(value)) as Map);
  }

  @override
  Future<void> write(Map<String, dynamic> value) async {
    snapshot = Map<String, dynamic>.from(jsonDecode(jsonEncode(value)) as Map);
  }
}

class _PaginatedNotificationService implements NotificationService {
  _PaginatedNotificationService(
    this.notifications, {
    this.failRequests = false,
  });

  final List<NotificationModel> notifications;
  final bool failRequests;

  @override
  Future<List<NotificationModel>> fetchHistory() async => notifications;

  @override
  Future<NotificationHistoryPage> fetchHistoryPage({
    required NotificationHistoryCursor? cursor,
    int limit = 5,
  }) async {
    if (failRequests) throw StateError('Offline');

    final sorted = notifications.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final cursorIndex = cursor == null
        ? -1
        : sorted.indexWhere((item) => item.id == cursor.documentId);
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
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
