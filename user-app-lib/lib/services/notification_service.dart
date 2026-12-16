import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../core/constants/storage_keys.dart';
import '../core/router/app_router.dart';
import '../models/customer_notification_model.dart';

const _customerTopic = 'all_customers';
const _notificationChannel = AndroidNotificationChannel(
  'rdx_notifications',
  'RDX Notifications',
  description: 'Notifications from RDX',
  importance: Importance.max,
);

final FlutterLocalNotificationsPlugin _localNotifications =
    FlutterLocalNotificationsPlugin();

void _openNotificationsScreen([CustomerNotification? notification]) {
  appRouter.go(AppRoutes.notifications, extra: notification);
}

CustomerNotification? _notificationFromPayload(String? payload) {
  if (payload == null || payload.isEmpty) return null;

  try {
    final decoded = jsonDecode(payload);
    if (decoded is! Map<String, dynamic>) return null;

    final id = decoded['id'];
    final title = decoded['title'];
    final message = decoded['message'];
    if (id is! String || title is! String || message is! String) return null;

    final timestamp = decoded['createdAt'];
    return CustomerNotification(
      id: id,
      title: title,
      message: message,
      createdAt: timestamp is String ? DateTime.tryParse(timestamp) : null,
    );
  } on FormatException {
    return null;
  }
}

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  if (message.notification == null) {
    await _initializeLocalNotifications();
    await _showLocalNotification(message);
  }
}

Future<void> _initializeLocalNotifications() async {
  await _localNotifications.initialize(
    const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    ),
    onDidReceiveNotificationResponse: (response) {
      _openNotificationsScreen(
        _notificationFromPayload(response.payload),
      );
    },
  );
  await _localNotifications
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(_notificationChannel);
}

Future<void> _showLocalNotification(RemoteMessage message) async {
  final title = message.notification?.title ?? message.data['title'] as String?;
  final body = message.notification?.body ??
      message.data['body'] as String? ??
      message.data['message'] as String?;
  if (title == null && body == null) return;

  await _localNotifications.show(
    DateTime.now().millisecondsSinceEpoch.remainder(1 << 31),
    title ?? 'RDX',
    body,
    NotificationDetails(
      android: AndroidNotificationDetails(
        _notificationChannel.id,
        _notificationChannel.name,
        channelDescription: _notificationChannel.description,
        importance: Importance.max,
        priority: Priority.high,
      ),
      iOS: const DarwinNotificationDetails(),
    ),
    payload: jsonEncode({
      'id': message.data['notification_id'] ??
          message.messageId ??
          DateTime.now().millisecondsSinceEpoch.toString(),
      'title': title ?? 'RDX',
      'message': body ?? '',
      'createdAt': (message.sentTime ?? DateTime.now()).toIso8601String(),
    }),
  );
}

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  Future<void> _authUpdates = Future<void>.value();
  Future<NotificationSettings>? _permissionRequest;
  String? _registeredUserId;
  String? _registeredToken;
  String? _signingOutUserId;

  bool get _isSupportedPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  bool get supportsNotifications => _isSupportedPlatform;

  bool get cachedNotificationsEnabled =>
      _isSupportedPlatform && _inAppNotificationsEnabled;

  bool get _inAppNotificationsEnabled =>
      Hive.box<bool>(StorageKeys.preferencesBox)
          .get(StorageKeys.notificationsEnabled, defaultValue: true) ??
      true;

  Future<void> initialize() async {
    if (!_isSupportedPlatform) return;

    try {
      await _initializeLocalNotifications();
      final launchDetails =
          await _localNotifications.getNotificationAppLaunchDetails();
      if (launchDetails?.didNotificationLaunchApp ?? false) {
        _openNotificationsScreen(
          _notificationFromPayload(
            launchDetails?.notificationResponse?.payload,
          ),
        );
      }
    } catch (error, stackTrace) {
      debugPrint(
          '[Notifications] Could not initialize local notifications: $error');
      debugPrintStack(stackTrace: stackTrace);
    }

    FirebaseMessaging.onBackgroundMessage(
      firebaseMessagingBackgroundHandler,
    );

    try {
      await FirebaseMessaging.instance
          .setForegroundNotificationPresentationOptions(
        alert: false,
        badge: false,
        sound: false,
      );
    } catch (error, stackTrace) {
      debugPrint(
        '[Notifications] Could not configure foreground presentation: $error',
      );
      debugPrintStack(stackTrace: stackTrace);
    }

    FirebaseMessaging.onMessage.listen(
      (message) {
        if (!_inAppNotificationsEnabled) return;
        unawaited(_showLocalNotification(message).catchError(
          (Object error, StackTrace stackTrace) {
            debugPrint('[Notifications] Could not show notification: $error');
            debugPrintStack(stackTrace: stackTrace);
          },
        ));
      },
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('[Notifications] Foreground message stream failed: $error');
        debugPrintStack(stackTrace: stackTrace);
      },
    );
    FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationTap);
    FirebaseMessaging.instance.onTokenRefresh.listen(
      _queueTokenRegistration,
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('[Notifications] FCM token refresh failed: $error');
        debugPrintStack(stackTrace: stackTrace);
      },
    );

    try {
      final initialMessage =
          await FirebaseMessaging.instance.getInitialMessage();
      if (initialMessage != null) _handleNotificationTap(initialMessage);
    } catch (error, stackTrace) {
      debugPrint('[Notifications] Could not read initial message: $error');
      debugPrintStack(stackTrace: stackTrace);
    }

    if (_inAppNotificationsEnabled) {
      unawaited(
        _requestPermission().then<void>(
          (_) {},
          onError: (Object error, StackTrace stackTrace) {
            debugPrint('[Notifications] Could not request permission: $error');
            debugPrintStack(stackTrace: stackTrace);
          },
        ),
      );
    }
    FirebaseAuth.instance.authStateChanges().listen(
      _queueAuthUpdate,
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('[Notifications] Auth state stream failed: $error');
        debugPrintStack(stackTrace: stackTrace);
      },
    );
  }

  Future<NotificationSettings> _requestPermission() {
    return _permissionRequest ??= _requestPermissionImpl().whenComplete(() {
      _permissionRequest = null;
    });
  }

  Future<NotificationSettings> _requestPermissionImpl() async {
    final settings = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    debugPrint(
      '[Notifications] Permission status: ${settings.authorizationStatus}',
    );
    return settings;
  }

  Future<bool> getNotificationsEnabled() async {
    if (!_isSupportedPlatform || !_inAppNotificationsEnabled) return false;
    final settings = await FirebaseMessaging.instance.getNotificationSettings();
    return _isAuthorized(settings.authorizationStatus);
  }

  Future<bool> setNotificationsEnabled(bool enabled) async {
    if (!_isSupportedPlatform) return false;

    if (enabled) {
      final settings = await _requestPermission();
      if (!_isAuthorized(settings.authorizationStatus)) return false;

      await _authUpdates;
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final token = await FirebaseMessaging.instance.getToken();
        if (token == null) {
          throw StateError('Firebase Messaging did not return a device token.');
        }
        await FirebaseMessaging.instance.subscribeToTopic(_customerTopic);
        await _registerDeviceToken(user, token);
      }
      await Hive.box<bool>(StorageKeys.preferencesBox)
          .put(StorageKeys.notificationsEnabled, true);
      return true;
    }

    await _authUpdates;
    await FirebaseMessaging.instance.unsubscribeFromTopic(_customerTopic);
    final user = FirebaseAuth.instance.currentUser;
    final token = user != null && _registeredUserId == user.uid
        ? _registeredToken
        : await FirebaseMessaging.instance.getToken();
    if (user != null && token != null) {
      final tokenId = base64Url.encode(utf8.encode(token)).replaceAll('=', '');
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('fcm_tokens')
          .doc(tokenId)
          .delete();
    }
    await FirebaseMessaging.instance.deleteToken();
    _registeredUserId = null;
    _registeredToken = null;
    await Hive.box<bool>(StorageKeys.preferencesBox)
        .put(StorageKeys.notificationsEnabled, false);
    return false;
  }

  bool _isAuthorized(AuthorizationStatus status) =>
      status == AuthorizationStatus.authorized ||
      status == AuthorizationStatus.provisional;

  Future<void> _removeNotificationRegistration(User user) async {
    final token = _registeredUserId == user.uid
        ? _registeredToken
        : await FirebaseMessaging.instance.getToken();
    if (token == null) return;
    final tokenId = base64Url.encode(utf8.encode(token)).replaceAll('=', '');
    await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('fcm_tokens')
        .doc(tokenId)
        .delete();
    if (_registeredUserId == user.uid) {
      _registeredUserId = null;
      _registeredToken = null;
    }
  }

  void _queueAuthUpdate(User? user) {
    _authUpdates = _authUpdates.then((_) async {
      try {
        if (user == null) {
          try {
            await FirebaseMessaging.instance
                .unsubscribeFromTopic(_customerTopic);
          } finally {
            _signingOutUserId = null;
          }
          return;
        }

        if (_signingOutUserId == user.uid) return;
        if (!_inAppNotificationsEnabled) return;
        final permission = await _requestPermission();
        if (!_isAuthorized(permission.authorizationStatus)) return;
        if (FirebaseAuth.instance.currentUser?.uid != user.uid) return;
        final token = await FirebaseMessaging.instance.getToken();
        if (token == null) {
          throw StateError('Firebase Messaging did not return a device token.');
        }
        await FirebaseMessaging.instance.subscribeToTopic(_customerTopic);
        await _registerDeviceToken(user, token);
      } catch (error, stackTrace) {
        debugPrint(
          '[Notifications] Could not update notification registration: $error',
        );
        debugPrintStack(stackTrace: stackTrace);
      }
    });
  }

  void _queueTokenRegistration(String token) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.uid == _signingOutUserId) return;
    _authUpdates = _authUpdates.then((_) async {
      try {
        await _registerDeviceToken(user, token);
      } catch (error, stackTrace) {
        debugPrint(
          '[Notifications] Could not save refreshed FCM token: $error',
        );
        debugPrintStack(stackTrace: stackTrace);
      }
    });
  }

  Future<void> _registerDeviceToken(User user, String token) async {
    if (FirebaseAuth.instance.currentUser?.uid != user.uid ||
        user.uid == _signingOutUserId) {
      return;
    }
    final tokenId = base64Url.encode(utf8.encode(token)).replaceAll('=', '');
    await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('fcm_tokens')
        .doc(tokenId)
        .set({
      'token': token,
      'platform': defaultTargetPlatform.name,
      'updated_at': FieldValue.serverTimestamp(),
    });
    _registeredUserId = user.uid;
    _registeredToken = token;
  }

  Future<void> unregisterCurrentDevice() async {
    if (!_isSupportedPlatform) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    _signingOutUserId = user.uid;
    try {
      await _authUpdates;
      if (FirebaseAuth.instance.currentUser?.uid != user.uid) {
        throw StateError('The signed-in user changed while signing out.');
      }
      await _removeNotificationRegistration(user);
      await FirebaseMessaging.instance.unsubscribeFromTopic(_customerTopic);
      _registeredUserId = null;
      _registeredToken = null;
    } catch (_) {
      _signingOutUserId = null;
      rethrow;
    }
  }

  void _handleNotificationTap(RemoteMessage message) {
    debugPrint(
      '[Notifications] Opened notification: '
      '${message.data['notification_id'] ?? message.messageId ?? 'unknown'}',
    );
    final title = message.notification?.title ??
        (message.data['title'] is String
            ? message.data['title'] as String
            : null);
    final body = message.notification?.body ??
        (message.data['body'] is String
            ? message.data['body'] as String
            : null) ??
        (message.data['message'] is String
            ? message.data['message'] as String
            : null);
    final notification = title == null && body == null
        ? null
        : CustomerNotification(
            id: message.data['notification_id'] as String? ??
                message.messageId ??
                DateTime.now().millisecondsSinceEpoch.toString(),
            title: title ?? 'RDX',
            message: body ?? '',
            createdAt: message.sentTime ?? DateTime.now(),
          );
    _openNotificationsScreen(notification);
  }
}
