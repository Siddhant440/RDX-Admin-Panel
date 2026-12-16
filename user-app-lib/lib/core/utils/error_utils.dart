import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../errors/error_mapper.dart';
import '../errors/error_type.dart';
import '../widgets/full_screen_error_view.dart';

/// Helpers for Riverpod screens that must swap the entire body for
/// [FullScreenErrorView] on failure.
extension AsyncValueErrorX<T> on AsyncValue<T> {
  /// True when this value represents a fatal error for the current screen.
  bool get isScreenError => hasError && !isLoading;

  /// Safe user message extracted via [ErrorMapper].
  String get userErrorMessage => ErrorMapper.userMessage(error);
}

/// Returns the first failed screen dependency, including a failed refresh that
/// still has stale data. Loading/retrying values are left to their shimmer.
AsyncValue<dynamic>? firstScreenError(
  List<AsyncValue<dynamic>> values,
) {
  for (final value in values) {
    if (value.isScreenError) return value;
  }
  return null;
}

/// Consistent, user-safe full-screen presentation for a failed API dependency.
Widget screenErrorView(
  Object error, {
  required VoidCallback onRetry,
  StackTrace? stackTrace,
  VoidCallback? onBack,
  String retryLabel = 'Try again',
  String fallbackMessage = 'Something went wrong',
  String? supportTextOverride,
}) {
  final mapped = ErrorMapper.map(error, stackTrace);
  final message = mapped.message == 'Something went wrong'
      ? fallbackMessage
      : mapped.message;
  final supportText = switch (mapped.type) {
    ErrorType.network => 'Check your internet connection and try again.',
    ErrorType.timeout =>
      'The request took too long. Check your connection and try again.',
    ErrorType.server =>
      'The service is temporarily unavailable. Please try again.',
    ErrorType.permission => 'You do not have access to this information.',
    _ => 'Please try again. If the problem continues, contact support.',
  };

  return FullScreenErrorView(
    message: message,
    supportText: supportTextOverride ?? supportText,
    onRetry: onRetry,
    retryLabel: retryLabel,
    onBack: onBack,
  );
}

/// Builds either the normal child or a full-screen error.
///
/// Use this as the top-level body of any screen that depends on one or more
/// required AsyncValues.
Widget buildWithScreenError({
  required List<AsyncValue<dynamic>> values,
  required Widget Function() data,
  VoidCallback? onRetry,
  String fallbackMessage = 'Something went wrong',
}) {
  final failure = firstScreenError(values);
  if (failure != null) {
    if (onRetry != null) {
      return screenErrorView(
        failure.error!,
        stackTrace: failure.stackTrace,
        onRetry: onRetry,
      );
    }
    final message = ErrorMapper.userMessage(failure.error);
    return FullScreenErrorView(
      message: message.isNotEmpty ? message : fallbackMessage,
    );
  }
  return data();
}

/// Convenience for a single AsyncValue.
Widget whenScreenData<T>({
  required AsyncValue<T> value,
  required Widget Function(T data) data,
  Widget? loading,
  VoidCallback? onRetry,
  String fallbackMessage = 'Something went wrong',
}) {
  return value.when(
    data: data,
    loading: () => loading ?? const SizedBox.shrink(),
    error: (error, stackTrace) {
      if (onRetry != null) {
        return screenErrorView(
          error,
          stackTrace: stackTrace,
          onRetry: onRetry,
        );
      }
      final message = ErrorMapper.userMessage(error);
      return FullScreenErrorView(
        message: message.isNotEmpty ? message : fallbackMessage,
      );
    },
  );
}

/// Returns a whole-screen error when any required screen dependency failed.
Widget? screenErrorForValues({
  required List<AsyncValue<dynamic>> values,
  required VoidCallback onRetry,
  VoidCallback? onBack,
  String fallbackMessage = 'Something went wrong',
  String? supportText,
}) {
  final failure = firstScreenError(values);
  if (failure == null) return null;

  return screenErrorView(
    failure.error!,
    stackTrace: failure.stackTrace,
    onRetry: onRetry,
    onBack: onBack,
    fallbackMessage: fallbackMessage,
    supportTextOverride: supportText,
  );
}
