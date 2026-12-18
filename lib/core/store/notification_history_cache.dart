import 'dart:convert';

import 'package:hive_flutter/hive_flutter.dart';

class NotificationHistoryCache {
  static const _boxName = 'notification_history_cache_v1';
  static const _key = 'sent_history';

  static Future<Box<String>>? _boxFuture;

  static Future<Box<String>> _box() {
    return _boxFuture ??= () async {
      await Hive.initFlutter();
      return Hive.openBox<String>(_boxName);
    }();
  }

  Future<Map<String, dynamic>?> read() async {
    try {
      final box = await _box();
      final raw = box.get(_key);
      if (raw == null) return null;
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return null;
    }
  }

  Future<void> write(Map<String, dynamic> snapshot) async {
    try {
      final box = await _box();
      await box.put(_key, jsonEncode(snapshot));
    } catch (_) {}
  }

  Future<void> clear() async {
    try {
      final box = await _box();
      await box.delete(_key);
    } catch (_) {}
  }
}
