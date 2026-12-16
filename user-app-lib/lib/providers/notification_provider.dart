import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/cache/cache_keys.dart';
import '../core/cache/cache_service.dart';
import '../models/customer_notification_model.dart';
import '../services/notification_inbox_service.dart';
import 'auth_provider.dart';

final notificationInboxServiceProvider =
    Provider<NotificationInboxService>((ref) {
  return NotificationInboxService();
});

final customerNotificationsProvider =
    StreamProvider<List<CustomerNotification>>((ref) async* {
  final user = await ref.watch(authStateProvider.future);
  if (user == null) {
    yield const [];
    return;
  }

  yield* ref
      .watch(notificationInboxServiceProvider)
      .watchCustomerNotifications();
});

final notificationCurrentUserIdProvider = Provider<String?>(
  (ref) => ref.watch(authStateProvider).valueOrNull?.uid,
);

final notificationLastSeenAtProvider =
    StateProvider.family<int?, String>((ref, userId) {
  final savedAt =
      CacheService.instance.getPayload(CacheKeys.notificationLastSeen(userId));
  return savedAt is num ? savedAt.toInt() : null;
});
