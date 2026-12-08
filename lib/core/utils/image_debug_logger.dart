import 'package:flutter/foundation.dart';

void debugLogImageResponse(
  String source,
  Iterable<MapEntry<String, Map<String, dynamic>>> records,
) {
  if (!kDebugMode) return;

  final entries = records.toList(growable: false);
  debugPrint('[ImageDebug][$source] records=${entries.length}');
  for (final entry in entries) {
    final imageFields = <String, Object?>{};
    for (final key in ['image_url', 'imageUrl', 'image', 'images']) {
      if (entry.value.containsKey(key)) {
        imageFields[key] = _describeImageValue(entry.value[key]);
      }
    }
    debugPrint('[ImageDebug][$source] id=${entry.key} fields=$imageFields');
  }
}

void debugLogImageLoadFailure({
  required String source,
  required String recordId,
  required String imageUrl,
  required Object error,
}) {
  if (!kDebugMode) return;

  final safeUrl = _safeImageUrl(imageUrl);
  final safeError = error.toString().replaceAll(imageUrl, safeUrl);
  debugPrint(
    '[ImageDebug][$source] image load failed '
    'id=$recordId url=$safeUrl error=$safeError',
  );
}

Object? _describeImageValue(Object? value) {
  if (value is String) return _safeImageUrl(value);
  if (value is List) {
    return value.take(3).map(_describeImageValue).toList(growable: false);
  }
  if (value is Map) {
    return {
      for (final entry in value.entries)
        entry.key.toString(): entry.key.toString().toLowerCase().contains(
                  RegExp(r'image|url|path'),
                )
            ? _describeImageValue(entry.value)
            : '<${entry.value.runtimeType}>',
    };
  }
  return value == null ? null : '<${value.runtimeType}>';
}

String _safeImageUrl(String value) {
  final trimmed = value.trim();
  final uri = Uri.tryParse(trimmed);
  if (uri == null) return '<invalid URI length=${trimmed.length}>';

  final safeUri = Uri(
    scheme: uri.scheme.isEmpty ? null : uri.scheme,
    userInfo: '',
    host: uri.host.isEmpty ? null : uri.host,
    port: uri.hasPort ? uri.port : null,
    path: uri.path,
  );
  if (!uri.hasQuery) return safeUri.toString();

  return '$safeUri?[redacted query keys: '
      '${uri.queryParameters.keys.join(', ')}]';
}
