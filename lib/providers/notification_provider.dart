import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/order_model.dart';
import '../models/notification_model.dart';
import '../services/notification_service.dart';
import '../services/notification_sound_service.dart';
import '../services/order_service.dart';

class NotificationProvider extends ChangeNotifier {
  NotificationProvider(
    this._service, {
    OrderService Function()? orderServiceFactory,
    Future<void> Function()? playSound,
    Future<void> Function()? stopSound,
  })  : _orderServiceFactory = orderServiceFactory ?? (() => OrderService()),
        _playSound = playSound ?? NotificationSoundService.play,
        _stopSound = stopSound ?? NotificationSoundService.stop;

  final NotificationService _service;
  final OrderService Function() _orderServiceFactory;
  final Future<void> Function() _playSound;
  final Future<void> Function() _stopSound;
  OrderService? _orderService;

  List<NotificationModel> history = [];
  List<NotificationModel> activity = [];
  final List<NotificationModel> incomingActivity = [];
  final Map<String, Timer> _orderRingtoneTimers = {};
  final Map<String, Timer> _orderRingtoneDeadlines = {};
  final Map<String, StreamSubscription<OrderModel?>> _orderSubscriptions = {};

  List<NotificationModel> get queuedScheduledBroadcasts {
    final queued = history
        .where(
          (notification) =>
              notification.shouldShowInAdminHistory &&
              notification.scheduled &&
              notification.scheduledAt != null &&
              notification.sentAt == null &&
              notification.deliveryStatus != 'sent' &&
              notification.deliveryStatus != 'sending',
        )
        .toList()
      ..sort(
        (a, b) => a.scheduledAt!.compareTo(b.scheduledAt!),
      );
    return queued;
  }

  bool isLoading = false;
  bool isActivityLoading = false;

  String? errorMessage;
  String? activityErrorMessage;

  NotificationAudience audience = NotificationAudience.allApp;
  StreamSubscription<List<NotificationModel>>? _activitySubscription;
  String? _activityUid;
  bool _hasActivitySnapshot = false;

  int unreadActivityCountFor(String? uid) {
    if (uid == null) return 0;
    return activity.where((notification) => !notification.isReadBy(uid)).length;
  }

  void watchAdminActivity(String uid) {
    if (_activityUid == uid && _activitySubscription != null) return;

    _stopAllIncomingOrderAlerts();
    _activityUid = uid;
    activity = [];
    incomingActivity.clear();
    _hasActivitySnapshot = false;
    activityErrorMessage = null;
    isActivityLoading = true;
    notifyListeners();
    _activitySubscription?.cancel();
    _activitySubscription = _service.watchAdminActivity().listen(
      (notifications) {
        final hadActivitySnapshot = _hasActivitySnapshot;
        final knownIds = activity.map((item) => item.id).toSet();
        activity = notifications;
        if (!hadActivitySnapshot) {
          for (final notification in notifications.where(_isNewAppOrder)) {
            _startIncomingOrderAlert(notification, restoreToast: true);
          }
        } else {
          final newNotifications = notifications
              .where((item) => !knownIds.contains(item.id))
              .toList(growable: false);
          if (newNotifications.isNotEmpty) {
            for (final notification in newNotifications) {
              if (_isNewAppOrder(notification)) {
                if (_isOrderDecisionActive(notification)) {
                  incomingActivity.add(notification);
                }
                _startIncomingOrderAlert(notification);
              } else {
                incomingActivity.add(notification);
              }
            }
            if (newNotifications.any((item) => !_isNewAppOrder(item))) {
              _playIncomingActivitySound();
            }
          }
        }
        _hasActivitySnapshot = true;
        activityErrorMessage = null;
        isActivityLoading = false;
        notifyListeners();
      },
      onError: (Object error, StackTrace stackTrace) {
        activityErrorMessage = 'Failed to load business activity.';
        isActivityLoading = false;
        notifyListeners();
      },
    );
  }

  void _playIncomingActivitySound() {
    unawaited(
      _playSound().catchError(
        (Object error, StackTrace stackTrace) {
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: error,
              stack: stackTrace,
              library: 'notification provider',
              context: ErrorDescription(
                'while playing an incoming notification sound',
              ),
            ),
          );
        },
      ),
    );
  }

  void _stopIncomingActivitySound() {
    unawaited(
      _stopSound().catchError(
        (Object error, StackTrace stackTrace) {
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: error,
              stack: stackTrace,
              library: 'notification provider',
              context: ErrorDescription(
                'while stopping an incoming notification sound',
              ),
            ),
          );
        },
      ),
    );
  }

  bool _isNewAppOrder(NotificationModel notification) =>
      notification.category == 'order' &&
      notification.title.trim().toLowerCase() == 'new app order' &&
      notification.sourceId?.trim().isNotEmpty == true;

  bool _isOrderDecisionActive(NotificationModel notification) =>
      notification.orderDecisionDeadline.isAfter(DateTime.now());

  void _startIncomingOrderAlert(
    NotificationModel notification, {
    bool restoreToast = false,
  }) {
    if (!_isOrderDecisionActive(notification)) return;
    final orderId = notification.sourceId!;
    if (_orderSubscriptions.containsKey(orderId)) return;

    final service = _orderService ??= _orderServiceFactory();
    _orderSubscriptions[orderId] = service.watchOrderById(orderId).listen(
      (order) {
        if (order == null) return;
        if (order.orderSource != OrderSource.app ||
            order.status != OrderStatus.pending) {
          resolveIncomingOrder(orderId);
          return;
        }
        if (restoreToast &&
            !incomingActivity.any(
              (item) => _isNewAppOrder(item) && item.sourceId == orderId,
            )) {
          incomingActivity.add(notification);
          notifyListeners();
        }
        if (!_orderRingtoneTimers.containsKey(orderId)) {
          _startOrderRingtone(notification);
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stackTrace,
            library: 'notification provider',
            context: ErrorDescription(
              'while watching an incoming app order decision',
            ),
          ),
        );
      },
    );
  }

  void _startOrderRingtone(NotificationModel notification) {
    final orderId = notification.sourceId!;
    final remaining = notification.createdAt
        .add(const Duration(minutes: 3))
        .difference(DateTime.now());
    final duration = remaining > const Duration(minutes: 3)
        ? const Duration(minutes: 3)
        : remaining;
    if (duration <= Duration.zero) return;

    _playIncomingActivitySound();
    _orderRingtoneTimers[orderId] = Timer.periodic(
      const Duration(seconds: 10),
      (_) => _playIncomingActivitySound(),
    );
    _orderRingtoneDeadlines[orderId] = Timer(duration, () {
      _orderRingtoneTimers.remove(orderId)?.cancel();
      _orderRingtoneDeadlines.remove(orderId);
      if (_orderRingtoneTimers.isEmpty) {
        _stopIncomingActivitySound();
      }
    });
  }

  void _stopIncomingOrderAlert(String orderId) {
    final wasRinging = _orderRingtoneTimers.remove(orderId) != null;
    _orderRingtoneDeadlines.remove(orderId)?.cancel();
    final subscription = _orderSubscriptions.remove(orderId);
    if (subscription != null) unawaited(subscription.cancel());
    if (wasRinging && _orderRingtoneTimers.isEmpty) {
      _stopIncomingActivitySound();
    }
  }

  void resolveIncomingOrder(String orderId) {
    _stopIncomingOrderAlert(orderId);
    final resolved = activity
        .where(
          (notification) =>
              _isNewAppOrder(notification) && notification.sourceId == orderId,
        )
        .toList(growable: false);
    incomingActivity.removeWhere(
      (notification) =>
          _isNewAppOrder(notification) && notification.sourceId == orderId,
    );
    final uid = _activityUid;
    if (uid != null) {
      for (final notification in resolved) {
        unawaited(markActivityRead(notification.id, uid));
      }
    }
    notifyListeners();
  }

  void stopAdminActivityWatch() {
    _stopAllIncomingOrderAlerts();
    _activityUid = null;
    _activitySubscription?.cancel();
    _activitySubscription = null;
    activity = [];
    incomingActivity.clear();
    _hasActivitySnapshot = false;
    isActivityLoading = false;
    activityErrorMessage = null;
    notifyListeners();
  }

  void _stopAllIncomingOrderAlerts() {
    final wasRinging = _orderRingtoneTimers.isNotEmpty;
    for (final timer in _orderRingtoneTimers.values) {
      timer.cancel();
    }
    for (final timer in _orderRingtoneDeadlines.values) {
      timer.cancel();
    }
    for (final subscription in _orderSubscriptions.values) {
      unawaited(subscription.cancel());
    }
    _orderRingtoneTimers.clear();
    _orderRingtoneDeadlines.clear();
    _orderSubscriptions.clear();
    if (wasRinging) _stopIncomingActivitySound();
  }

  Future<void> refreshAdminActivity() async {
    isActivityLoading = true;
    activityErrorMessage = null;
    notifyListeners();
    try {
      activity = await _service.fetchAdminActivity();
    } catch (error) {
      activityErrorMessage = 'Failed to load business activity.';
    } finally {
      isActivityLoading = false;
      notifyListeners();
    }
  }

  Future<bool> markActivityRead(String notificationId, String uid) async {
    try {
      await _service.markActivityRead(notificationId, uid);
      activity = activity
          .map(
              (item) => item.id == notificationId ? item.withReadBy(uid) : item)
          .toList(growable: false);
      notifyListeners();
      return true;
    } catch (error) {
      activityErrorMessage = 'Failed to mark notification as read.';
      notifyListeners();
      return false;
    }
  }

  void dismissIncomingActivity(String notificationId) {
    incomingActivity.removeWhere((item) => item.id == notificationId);
    notifyListeners();
  }

  Future<bool> markAllActivityRead(String uid) async {
    final unread = activity.where((item) => !item.isReadBy(uid)).toList();
    if (unread.isEmpty) return true;

    try {
      await _service.markAllActivityRead(
        unread.map((item) => item.id),
        uid,
      );
      activity =
          activity.map((item) => item.withReadBy(uid)).toList(growable: false);
      notifyListeners();
      return true;
    } catch (error) {
      activityErrorMessage = 'Failed to mark notifications as read.';
      notifyListeners();
      return false;
    }
  }

  Future<void> load() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      history = await _service.fetchHistory();
    } catch (e) {
      errorMessage = 'Failed to load notifications.';
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> sendBroadcast({
    required String title,
    required String message,
  }) async {
    if (title.trim().isEmpty || message.trim().isEmpty) {
      errorMessage = 'Please fill in both notification title and message.';
      notifyListeners();
      return false;
    }

    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final now = DateTime.now();

      final notification = NotificationModel(
        id: 'n${now.millisecondsSinceEpoch}',
        title: title.trim(),
        message: message.trim(),
        audience: NotificationAudience.allApp,
        createdAt: now,
        scheduledAt: null,
        sentAt: now,
        recipientCount: 0,
        scheduled: false,
      );

      await _service.sendBroadcast(notification);

      await load();

      return true;
    } catch (e) {
      errorMessage = 'Failed to send broadcast.';
      isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> scheduleBroadcast({
    required String title,
    required String message,
    required DateTime scheduledAt,
  }) async {
    if (title.trim().isEmpty || message.trim().isEmpty) {
      errorMessage = 'Please fill in both notification title and message.';
      notifyListeners();
      return false;
    }

    if (!scheduledAt.isAfter(DateTime.now())) {
      errorMessage = 'Please select a future date and time.';
      notifyListeners();
      return false;
    }

    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final now = DateTime.now();

      final notification = NotificationModel(
        id: 'n${now.millisecondsSinceEpoch}',
        title: title.trim(),
        message: message.trim(),
        audience: NotificationAudience.allApp,
        createdAt: now,
        scheduledAt: scheduledAt,
        sentAt: null,
        recipientCount: 0,
        scheduled: true,
      );

      await _service.scheduleBroadcast(
        notification,
        scheduledAt,
      );

      await load();

      return true;
    } catch (e) {
      errorMessage = 'Failed to schedule notification.';
      isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateScheduledBroadcast({
    required String notificationId,
    required String title,
    required String message,
    required DateTime scheduledAt,
  }) async {
    if (title.trim().isEmpty || message.trim().isEmpty) {
      errorMessage = 'Please fill in both notification title and message.';
      notifyListeners();
      return false;
    }

    if (!scheduledAt.isAfter(DateTime.now())) {
      errorMessage = 'Please select a future date and time.';
      notifyListeners();
      return false;
    }

    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      await _service.updateScheduledBroadcast(
        notificationId: notificationId,
        title: title,
        message: message,
        scheduledAt: scheduledAt,
      );
      await load();
      return true;
    } catch (e) {
      errorMessage = 'Failed to reschedule notification.';
      isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteScheduledBroadcast(String notificationId) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      await _service.deleteScheduledBroadcast(notificationId);
      await load();
      return true;
    } catch (e) {
      errorMessage = 'Failed to delete notification.';
      isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> sendScheduledBroadcastNow({
    required String notificationId,
    required String title,
    required String message,
  }) async {
    if (title.trim().isEmpty || message.trim().isEmpty) {
      errorMessage = 'Please fill in both notification title and message.';
      notifyListeners();
      return false;
    }

    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      await _service.sendScheduledBroadcastNow(
        notificationId: notificationId,
        title: title,
        message: message,
      );
      await load();
      return true;
    } catch (e) {
      errorMessage = 'Failed to send notification.';
      isLoading = false;
      notifyListeners();
      return false;
    }
  }

  void setError(String message) {
    errorMessage = message;
    notifyListeners();
  }

  void clearError() {
    errorMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _activitySubscription?.cancel();
    _stopAllIncomingOrderAlerts();
    super.dispose();
  }
}

/// Riverpod provider wrapping [NotificationProvider].
final notificationProvider = ChangeNotifierProvider<NotificationProvider>(
  (ref) => NotificationProvider(NotificationService()),
);
