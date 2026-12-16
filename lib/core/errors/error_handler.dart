import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/app_colors.dart';
import 'app_exception.dart';
import 'error_logger.dart';
import 'error_mapper.dart';

/// Installs global error hooks and provides helpers for guarded operations.
class ErrorHandler {
  ErrorHandler._();

  static bool _installed = false;

  static void install() {
    if (_installed) return;
    _installed = true;

    FlutterError.onError = (details) {
      ErrorLogger.log(
        details.exception,
        stackTrace: details.stack,
        context: 'FlutterError',
        operation: details.library,
      );
      if (kDebugMode) {
        FlutterError.presentError(details);
      }
    };

    ErrorWidget.builder = (details) {
      return const Material(
        color: AppColors.background,
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'This section could not be displayed.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textPrimary),
              ),
            ),
          ),
        ),
      );
    };

    PlatformDispatcher.instance.onError = (error, stackTrace) {
      ErrorLogger.log(
        error,
        stackTrace: stackTrace,
        context: 'PlatformDispatcher',
      );
      return true;
    };
  }

  static AppException handle(
    Object error, {
    StackTrace? stackTrace,
    String? context,
    String? operation,
  }) {
    final mapped = ErrorMapper.map(error, stackTrace);
    ErrorLogger.log(
      mapped,
      stackTrace: stackTrace ?? mapped.stackTrace,
      context: context,
      operation: operation,
    );
    return mapped;
  }

  static Future<T> guard<T>(
    Future<T> Function() body, {
    String? context,
    String? operation,
  }) async {
    try {
      return await body();
    } catch (error, stackTrace) {
      Error.throwWithStackTrace(
        handle(
          error,
          stackTrace: stackTrace,
          context: context,
          operation: operation,
        ),
        stackTrace,
      );
    }
  }
}

class AppErrorProviderObserver extends ProviderObserver {
  const AppErrorProviderObserver();

  @override
  void providerDidFail(
    ProviderBase<Object?> provider,
    Object error,
    StackTrace stackTrace,
    ProviderContainer container,
  ) {
    ErrorLogger.log(
      error,
      stackTrace: stackTrace,
      context: 'Riverpod provider',
      operation: provider.name ?? provider.runtimeType.toString(),
    );
  }
}
