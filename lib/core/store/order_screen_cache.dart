import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

class OrderScreenCache {
  static const _boxName = 'order_screen_cache_v1';
  static const _prefix = 'section:';

  static Future<Box<String>>? _boxFuture;

  static Future<Box<String>> _box() {
    return _boxFuture ??= () async {
      await Hive.initFlutter();
      return Hive.openBox<String>(_boxName);
    }();
  }

  Future<Map<String, dynamic>?> read(String sectionKey) async {
    try {
      final box = await _box();
      final raw = box.get('$_prefix$sectionKey');
      if (raw == null) return null;
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (error) {
      debugPrint('[OrderScreenCache] Could not read $sectionKey: $error');
      return null;
    }
  }

  Future<void> write(
    String sectionKey,
    Map<String, dynamic> snapshot,
  ) async {
    try {
      final box = await _box();
      await box.put('$_prefix$sectionKey', jsonEncode(snapshot));
    } catch (error) {
      debugPrint('[OrderScreenCache] Could not write $sectionKey: $error');
    }
  }
}
