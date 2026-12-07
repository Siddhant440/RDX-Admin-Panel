import 'package:flutter/foundation.dart';

import 'app_exception.dart';
import 'error_mapper.dart';
import 'error_type.dart';

/// Silent centralized logger. Never surfaces anything to the UI.
///
/// If Crashlytics (or another reporter) is later wired in, add the call here
/// only — do not log sensitive data.
class ErrorLogger {
  const ErrorLogger._();

  static final Expando<bool> _reported = Expando<bool>('reportedErrors');

  /// True if this underlying error was already logged (service, repository,
  /// provider and global handler can all see the same error).
  static bool _alreadyReported(Object error) {
    final Object key = error is AppException ? (error.cause ?? error) : error;
    if (key is String || key is num || key is bool) return false;
    if (_reported[key] == true) return true;
    _reported[key] = true;
    return false;
  }

  static void log(
    Object error, {
    StackTrace? stackTrace,
    String? context,
    String? operation,
    Map<String, Object?>? metadata,
  }) {
    if (_alreadyReported(error)) return;

    final appError = error is AppException
        ? error
        : ErrorMapper.map(error, stackTrace);

    final buffer = StringBuffer()
      ..writeln('[ErrorLogger]')
      ..writeln('  type      : ${appError.type.name}')
      ..writeln('  message   : ${appError.message}')
      ..writeln('  technical : ${appError.technicalMessage ?? '-'}')
      ..writeln('  code      : ${appError.code ?? '-'}')
      ..writeln('  context   : ${context ?? '-'}')
      ..writeln('  operation : ${operation ?? '-'}')
      ..writeln('  timestamp : ${DateTime.now().toIso8601String()}');

    if (metadata != null && metadata.isNotEmpty) {
      buffer.writeln('  metadata  : $metadata');
    }

    if (kDebugMode) {
      debugPrint(buffer.toString());
      if (stackTrace != null || appError.stackTrace != null) {
        debugPrint(
          (stackTrace ?? appError.stackTrace).toString(),
        );
      }
    }

    // Production path: integrate Firebase Crashlytics / Sentry here when
    // available. Example (do not enable without the dependency present):
    // FirebaseCrashlytics.instance.recordError(
    //   appError.cause ?? appError,
    //   stackTrace ?? appError.stackTrace,
    //   reason: context,
    //   information: [operation, metadata],
    // );
  }
}
