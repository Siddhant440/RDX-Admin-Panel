import 'dart:convert';

import 'package:hive_flutter/hive_flutter.dart';

class PromotionScreenCache {
  static const _boxName = 'promotion_screen_cache_v1';
  static const _prefix = 'screen:';

  static Future<Box<String>>? _boxFuture;

  static Future<Box<String>> _box() {
    return _boxFuture ??= () async {
      await Hive.initFlutter();
      return Hive.openBox<String>(_boxName);
    }();
  }

  Future<Map<String, dynamic>?> read(String key) async {
    try {
      final box = await _box();
      final raw = box.get('$_prefix$key');
      if (raw == null) return null;
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return null;
    }
  }

  Future<void> write(String key, Map<String, dynamic> snapshot) async {
    try {
      final box = await _box();
      await box.put('$_prefix$key', jsonEncode(snapshot));
    } catch (_) {}
  }
}
