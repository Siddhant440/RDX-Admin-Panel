import 'package:flutter/foundation.dart';

@immutable
class AdminSuccessNotification {
  const AdminSuccessNotification({
    required this.id,
    required this.message,
  });

  final int id;
  final String message;
}

class AdminSuccessNotificationService {
  AdminSuccessNotificationService._();

  static final ValueNotifier<AdminSuccessNotification?> current =
      ValueNotifier<AdminSuccessNotification?>(null);
  static final List<AdminSuccessNotification> _queued = [];
  static int _nextId = 0;

  static void show(String message) {
    final trimmedMessage = message.trim();
    if (trimmedMessage.isEmpty) return;

    final notification = AdminSuccessNotification(
      id: ++_nextId,
      message: trimmedMessage,
    );
    if (current.value == null) {
      current.value = notification;
    } else {
      _queued.add(notification);
    }
  }

  static void dismiss(int id) {
    if (current.value?.id != id) return;
    current.value = _queued.isEmpty ? null : _queued.removeAt(0);
  }

  static void clear() {
    _queued.clear();
    current.value = null;
  }
}
