import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/store/notification_activity_cache.dart';
import '../core/store/notification_history_cache.dart';
import '../models/order_model.dart';
import '../models/notification_model.dart';
import '../services/notification_service.dart';
import '../services/notification_sound_service.dart';
import '../services/order_service.dart';

class NotificationProvider extends ChangeNotifier {
  NotificationProvider(
    this._service, {
    NotificationHistoryCache? historyCache,
    NotificationActivityCache? activityCache,
    this.historyPageSize = 8,
    OrderService Function()? orderServiceFactory,
    Future<void> Function()? playSound,
    Future<void> Function()? playOrderAlert,
    Future<void> Function()? stopOrderAlert,
  })  : _orderServiceFactory = orderServiceFactory ?? (() => OrderService()),
        _historyCache = historyCache ?? NotificationHistoryCache(),
        _activityCache = activityCache ?? NotificationActivityCache(),
        _playSound = playSound ?? NotificationSoundService.play,
        _playOrderAlert =
            playOrderAlert ?? NotificationSoundService.playOrderAlert,
        _stopOrderAlert =
            stopOrderAlert ?? NotificationSoundService.stopOrderAlert;

  final NotificationService _service;
  final NotificationHistoryCache _historyCache;
  final NotificationActivityCache _activityCache;
  final int historyPageSize;
  final OrderService Function() _orderServiceFactory;
  final Future<void> Function() _playSound;
  final Future<void> Function() _playOrderAlert;
  final Future<void> Function() _stopOrderAlert;
  OrderService? _orderService;

  List<NotificationModel> history = [];
  List<NotificationModel> paginatedHistory = [];
  NotificationHistoryCursor? historyCursor;
  bool historyHasMore = false;
  bool isHistoryLoading = false;
  bool isHistoryLoadingMore = false;
  String? historyErrorMessage;
  bool _historyCacheRestored = false;

  List<NotificationModel> activity = [];
  static const int activityPageSize = 6;
  final Map<String, _NotificationActivityState> _activitySections = {
    'New Orders': _NotificationActivityState(),
    'Order Status': _NotificationActivityState(),
    'Payment': _NotificationActivityState(),
    'Support': _NotificationActivityState(),
  };
  final List<NotificationModel> incomingActivity = [];
  final Map<String, OrderModel> incomingOrders = {};
  final Set<String> _ringingOrderIds = {};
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

  List<NotificationModel> activityForSection(String title) =>
      _activitySections[title]?.notifications ?? const [];

  bool hasMoreActivitySection(String title) =>
      _activitySections[title]?.hasMore ?? false;

  bool isLoadingMoreActivitySection(String title) =>
      _activitySections[title]?.isLoadingMore ?? false;

  Future<void> loadMoreActivitySection(String title) async {
    final state = _activitySections[title];
    if (state == null ||
        !state.hasMore ||
        state.isLoadingMore ||
        state.cursor == null) {
      return;
    }
    state.isLoadingMore = true;
    activityErrorMessage = null;
    notifyListeners();
    try {
      final page = await _service.fetchAdminActivityPage(
        sectionTitle: title,
        cursor: state.cursor,
        limit: activityPageSize,
      );
      final seen = state.notifications.map((item) => item.id).toSet();
      state.notifications = [
        ...state.notifications,
        ...page.notifications.where((item) => !seen.contains(item.id)),
      ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      state.cursor = page.nextCursor;
      state.hasMore = page.hasMore;
      await _persistActivityCache();
    } catch (error) {
      activityErrorMessage = 'Could not load more $title notifications.';
    } finally {
      state.isLoadingMore = false;
      notifyListeners();
    }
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
    unawaited(_restoreActivityCache());
    _activitySubscription?.cancel();
    _activitySubscription = _service.watchAdminActivity().listen(
      (notifications) {
        final hadActivitySnapshot = _hasActivitySnapshot;
        final knownIds = activity.map((item) => item.id).toSet();
        activity = notifications;
        _syncActivitySections(notifications);
        final latestById = {
          for (final notification in notifications)
            notification.id: notification,
        };
        for (var index = 0; index < incomingActivity.length; index++) {
          incomingActivity[index] =
              latestById[incomingActivity[index].id] ?? incomingActivity[index];
        }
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

  void _playOrderAlertSound({bool retryOnFailure = true}) {
    unawaited(
      _playOrderAlert().catchError(
        (Object error, StackTrace stackTrace) {
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: error,
              stack: stackTrace,
              library: 'notification provider',
              context: ErrorDescription(
                'while playing a new app order alert sound',
              ),
            ),
          );
          if (retryOnFailure && _ringingOrderIds.isNotEmpty) {
            Timer(const Duration(milliseconds: 300), () {
              if (_ringingOrderIds.isNotEmpty) {
                _playOrderAlertSound(retryOnFailure: false);
              }
            });
          }
        },
      ),
    );
  }

  void _stopOrderAlertSound() {
    unawaited(
      _stopOrderAlert().catchError(
        (Object error, StackTrace stackTrace) {
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: error,
              stack: stackTrace,
              library: 'notification provider',
              context: ErrorDescription(
                'while stopping a new app order alert sound',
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
    var resolvedBeforeSubscriptionRegistered = false;
    final subscription = service.watchOrderById(orderId).listen(
      (order) {
        if (order == null) return;
        if (order.orderSource != OrderSource.app ||
            order.status != OrderStatus.pending) {
          resolvedBeforeSubscriptionRegistered =
              !_orderSubscriptions.containsKey(orderId);
          resolveIncomingOrder(orderId);
          return;
        }
        incomingOrders[orderId] = order;
        if (restoreToast &&
            !incomingActivity.any(
              (item) => _isNewAppOrder(item) && item.sourceId == orderId,
            )) {
          incomingActivity.add(notification);
        }
        notifyListeners();
        if (!_ringingOrderIds.contains(orderId)) {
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
    if (resolvedBeforeSubscriptionRegistered) {
      unawaited(subscription.cancel());
      return;
    }
    _orderSubscriptions[orderId] = subscription;
    _startOrderRingtone(notification);
  }

  void _startOrderRingtone(NotificationModel notification) {
    final orderId = notification.sourceId!;
    final remaining =
        notification.orderDecisionDeadline.difference(DateTime.now());
    if (remaining <= Duration.zero || _ringingOrderIds.contains(orderId)) {
      return;
    }

    final shouldStartRinging = _ringingOrderIds.isEmpty;
    _ringingOrderIds.add(orderId);
    if (shouldStartRinging) {
      _playOrderAlertSound();
    }
    _orderRingtoneDeadlines[orderId] =
        Timer(remaining, () => resolveIncomingOrder(orderId));
  }

  void _stopIncomingOrderAlert(String orderId) {
    final wasRinging = _ringingOrderIds.remove(orderId);
    incomingOrders.remove(orderId);
    _orderRingtoneDeadlines.remove(orderId)?.cancel();
    final subscription = _orderSubscriptions.remove(orderId);
    if (subscription != null) unawaited(subscription.cancel());
    if (wasRinging && _ringingOrderIds.isEmpty) {
      _stopOrderAlertSound();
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

  /// Hides the blocking prompt without changing or marking the order resolved.
  void deferIncomingOrderPrompt(String orderId) {
    final wasRinging = _ringingOrderIds.remove(orderId);
    if (wasRinging && _ringingOrderIds.isEmpty) {
      _stopOrderAlertSound();
    }
    incomingActivity.removeWhere(
      (notification) =>
          _isNewAppOrder(notification) && notification.sourceId == orderId,
    );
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
    final wasRinging = _ringingOrderIds.isNotEmpty;
    for (final timer in _orderRingtoneDeadlines.values) {
      timer.cancel();
    }
    for (final subscription in _orderSubscriptions.values) {
      unawaited(subscription.cancel());
    }
    _ringingOrderIds.clear();
    _orderRingtoneDeadlines.clear();
    _orderSubscriptions.clear();
    incomingOrders.clear();
    if (wasRinging) _stopOrderAlertSound();
  }

  void _syncActivitySections(List<NotificationModel> notifications) {
    for (final entry in _activitySections.entries) {
      final state = entry.value;
      final matching = notifications
          .where((notification) => _matchesActivitySection(
                notification,
                entry.key,
              ))
          .toList(growable: false);
      if (state.notifications.isEmpty) {
        state.notifications = matching.take(activityPageSize).toList();
      } else {
        final visibleIds = state.notifications.map((item) => item.id).toSet();
        state.notifications = [
          for (final item in state.notifications)
            notifications.firstWhere(
              (notification) => notification.id == item.id,
              orElse: () => item,
            ),
          ...matching.where((item) => !visibleIds.contains(item.id)),
        ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        state.notifications =
            state.notifications.take(activityPageSize).toList();
      }
      if (state.cursor == null && state.notifications.isNotEmpty) {
        final last = state.notifications.last;
        state.cursor = NotificationHistoryCursor(
          createdAt: last.createdAt,
          documentId: last.id,
        );
      }
      state.hasMore = matching.length >= activityPageSize ||
          notifications.length >= activityPageSize;
      notifyListeners();
    }
  }

  bool _matchesActivitySection(
    NotificationModel notification,
    String sectionTitle,
  ) {
    switch (sectionTitle) {
      case 'New Orders':
        return notification.category == 'order' && _isNewOrder(notification);
      case 'Order Status':
        return notification.category == 'order' && !_isNewOrder(notification);
      case 'Payment':
        return notification.category == 'payment' ||
            notification.category == 'refund';
      case 'Support':
        return notification.category == 'support';
      default:
        return false;
    }
  }

  bool _isNewOrder(NotificationModel notification) {
    final title = notification.title.toLowerCase();
    final message = notification.message.toLowerCase();
    return notification.category == 'order' &&
        (title.contains('new app order') ||
            title.contains('new order') ||
            title.contains('order placed') ||
            title.contains('order received') ||
            message.contains('placed order'));
  }

  Future<void> _restoreActivityCache() async {
    final snapshot = await _activityCache.read();
    if (snapshot == null) return;
    try {
      for (final entry in _activitySections.entries) {
        final section = snapshot[entry.key];
        if (section is! Map) continue;
        final notifications = (section['notifications'] as List? ?? const [])
            .whereType<Map>()
            .map(
              (record) => NotificationModel.fromJson(
                Map<String, dynamic>.from(record),
              ),
            )
            .toList(growable: false);
        final rawCursor = section['cursor'];
        entry.value.notifications = notifications;
        entry.value.cursor = rawCursor is Map
            ? NotificationHistoryCursor.fromJson(
                Map<String, dynamic>.from(rawCursor),
              )
            : null;
        entry.value.hasMore =
            section['has_more'] == true && entry.value.cursor != null;
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _persistActivityCache() {
    return _activityCache.write({
      for (final entry in _activitySections.entries)
        entry.key: {
          'notifications': entry.value.notifications
              .map((notification) => notification.toCacheJson())
              .toList(),
          'cursor': entry.value.cursor?.toJson(),
          'has_more': entry.value.hasMore,
        },
    });
  }

  Future<void> refreshAdminActivity() async {
    isActivityLoading = true;
    activityErrorMessage = null;
    notifyListeners();
    try {
      activity = await _service.fetchAdminActivity();
      _syncActivitySections(activity);
      await _persistActivityCache();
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

  Future<bool> deleteAdminActivity({
    Iterable<String>? notificationIds,
    String? sectionTitle,
  }) async {
    final ids = notificationIds?.toSet();
    try {
      await _service.deleteAdminActivity(
        notificationIds: ids,
        sectionTitle: sectionTitle,
      );
      if (ids == null) {
        activity = const [];
        incomingActivity.clear();
      } else {
        activity = activity
            .where((notification) => !ids.contains(notification.id))
            .toList(growable: false);
        incomingActivity
            .removeWhere((notification) => ids.contains(notification.id));
      }
      activityErrorMessage = null;
      notifyListeners();
      return true;
    } catch (error) {
      activityErrorMessage = 'Failed to delete notification(s).';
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

  Future<void> loadHistory() async {
    if (isHistoryLoading || isHistoryLoadingMore) return;

    isHistoryLoading = true;
    historyErrorMessage = null;
    notifyListeners();
    try {
      await _restoreHistoryCache();

      final targetCount =
          paginatedHistory.isEmpty ? historyPageSize : paginatedHistory.length;
      final refreshed = <NotificationModel>[];
      NotificationHistoryCursor? cursor;
      var hasMore = true;
      while (refreshed.length < targetCount && hasMore) {
        final page = await _service.fetchHistoryPage(
          cursor: cursor,
          limit: historyPageSize,
        );
        refreshed.addAll(page.notifications);
        cursor = page.nextCursor;
        hasMore = page.hasMore;
        if (page.notifications.isEmpty) break;
      }

      paginatedHistory = _uniqueHistory(refreshed);
      historyCursor = cursor;
      historyHasMore = hasMore;
      historyErrorMessage = null;
      await _persistHistoryCache();
    } catch (error) {
      historyErrorMessage =
          'Could not refresh notification history. Saved notifications remain available.';
    } finally {
      isHistoryLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadMoreHistory() async {
    if (isHistoryLoading ||
        isHistoryLoadingMore ||
        !historyHasMore ||
        historyCursor == null) {
      return;
    }

    isHistoryLoadingMore = true;
    historyErrorMessage = null;
    notifyListeners();
    try {
      final page = await _service.fetchHistoryPage(
        cursor: historyCursor,
        limit: historyPageSize,
      );
      paginatedHistory = _uniqueHistory([
        ...paginatedHistory,
        ...page.notifications,
      ]);
      historyCursor = page.nextCursor;
      historyHasMore = page.hasMore;
      historyErrorMessage = null;
      await _persistHistoryCache();
    } catch (error) {
      historyErrorMessage = 'Could not load more notifications.';
    } finally {
      isHistoryLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> _restoreHistoryCache() async {
    if (_historyCacheRestored) return;
    _historyCacheRestored = true;
    final snapshot = await _historyCache.read();
    if (snapshot == null) return;

    try {
      final records = snapshot['notifications'] as List? ?? const [];
      paginatedHistory = records
          .whereType<Map>()
          .map((record) =>
              NotificationModel.fromJson(Map<String, dynamic>.from(record)))
          .toList(growable: false);
      final rawCursor = snapshot['cursor'];
      historyCursor = rawCursor is Map
          ? NotificationHistoryCursor.fromJson(
              Map<String, dynamic>.from(rawCursor),
            )
          : null;
      historyHasMore = snapshot['has_more'] == true && historyCursor != null;
      notifyListeners();
    } catch (_) {
      paginatedHistory = [];
      historyCursor = null;
      historyHasMore = false;
    }
  }

  Future<void> _persistHistoryCache() => _historyCache.write({
        'notifications': paginatedHistory
            .map((notification) => notification.toCacheJson())
            .toList(),
        'cursor': historyCursor?.toJson(),
        'has_more': historyHasMore,
        'saved_at': DateTime.now().toIso8601String(),
      });

  List<NotificationModel> _uniqueHistory(
    Iterable<NotificationModel> notifications,
  ) {
    final seen = <String>{};
    return notifications
        .where((notification) => seen.add(notification.id))
        .toList(growable: false);
  }

  Future<bool> sendBroadcast({
    required String title,
    required String message,
    required NotificationTargetSection targetSection,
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
        targetSection: targetSection,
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
    required NotificationTargetSection targetSection,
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
        targetSection: targetSection,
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

class _NotificationActivityState {
  List<NotificationModel> notifications = [];
  NotificationHistoryCursor? cursor;
  bool hasMore = false;
  bool isLoadingMore = false;
}

/// Riverpod provider wrapping [NotificationProvider].
final notificationProvider = ChangeNotifierProvider<NotificationProvider>(
  (ref) => NotificationProvider(NotificationService()),
);
