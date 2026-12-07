import 'dart:async' as async;
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';

import 'app_exception.dart';

/// Converts any thrown object into a predictable [AppException].
///
/// Never exposes technical details to the UI. User-facing messages stay
/// generic ("Something went wrong") unless a safer, more specific phrase is
/// already used by the product (auth codes, etc.).
class ErrorMapper {
  const ErrorMapper._();

  static AppException map(
    Object error, [
    StackTrace? stackTrace,
  ]) {
    if (error is AppException) {
      return error;
    }

    if (error is FirebaseAuthException) {
      return _mapFirebaseAuth(error, stackTrace);
    }

    if (error is FirebaseException) {
      return _mapFirebase(error, stackTrace);
    }

    if (error is SocketException) {
      return NetworkException(
        message:
            'Unable to connect. Check your internet connection and try again.',
        technicalMessage: error.message,
        cause: error,
        stackTrace: stackTrace,
        code: 'socket',
      );
    }

    if (error is async.TimeoutException) {
      return TimeoutException(
        message: 'The request timed out. Check your connection and try again.',
        technicalMessage: error.message,
        cause: error,
        stackTrace: stackTrace,
        code: 'timeout',
      );
    }

    if (error is FormatException || error is TypeError) {
      return ParsingException(
        message: 'Something went wrong',
        technicalMessage: error.toString(),
        cause: error,
        stackTrace: stackTrace,
      );
    }

    if (error is HttpException) {
      return NetworkException(
        message:
            'Unable to reach the service. Check your connection and try again.',
        technicalMessage: error.message,
        cause: error,
        stackTrace: stackTrace,
      );
    }

    return UnknownException(
      message: 'Something went wrong',
      technicalMessage: error.toString(),
      cause: error,
      stackTrace: stackTrace,
    );
  }

  static AppException _mapFirebaseAuth(
    FirebaseAuthException e,
    StackTrace? stackTrace,
  ) {
    // Keep messages product-safe; do not leak codes or internal details.
    switch (e.code) {
      case 'invalid-verification-code':
        return ValidationException(
          message: 'That code is incorrect. Please check and try again.',
          technicalMessage: '${e.code}: ${e.message}',
          cause: e,
          stackTrace: stackTrace,
          code: e.code,
        );
      case 'session-expired':
        return ValidationException(
          message: 'This code has expired. Tap Resend OTP to get a new one.',
          technicalMessage: '${e.code}: ${e.message}',
          cause: e,
          stackTrace: stackTrace,
          code: e.code,
        );
      case 'invalid-phone-number':
        return ValidationException(
          message: 'That phone number looks invalid.',
          technicalMessage: '${e.code}: ${e.message}',
          cause: e,
          stackTrace: stackTrace,
          code: e.code,
        );
      case 'too-many-requests':
        return RateLimitException(
          message: 'Too many attempts. Please try again later.',
          technicalMessage: '${e.code}: ${e.message}',
          cause: e,
          stackTrace: stackTrace,
          code: e.code,
        );
      case 'network-request-failed':
        return NetworkException(
          message:
              'No internet connection. Check your connection and try again.',
          technicalMessage: '${e.code}: ${e.message}',
          cause: e,
          stackTrace: stackTrace,
          code: e.code,
        );
      case 'quota-exceeded':
        return RateLimitException(
          message: 'The verification service is temporarily unavailable.',
          technicalMessage: '${e.code}: ${e.message}',
          cause: e,
          stackTrace: stackTrace,
          code: e.code,
        );
      case 'app-not-authorized':
      case 'missing-client-identifier':
        return AuthException(
          message: 'Unable to verify this app. Please try again later.',
          technicalMessage: '${e.code}: ${e.message}',
          cause: e,
          stackTrace: stackTrace,
          code: e.code,
        );
      case 'user-disabled':
        return AuthException(
          message: 'This account cannot be used to sign in.',
          technicalMessage: '${e.code}: ${e.message}',
          cause: e,
          stackTrace: stackTrace,
          code: e.code,
        );
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return AuthException(
          message: 'The sign-in details could not be verified.',
          technicalMessage: '${e.code}: ${e.message}',
          cause: e,
          stackTrace: stackTrace,
          code: e.code,
        );
    }

    return AuthException(
      message: 'Something went wrong. Please try again.',
      technicalMessage: '${e.code}: ${e.message}',
      cause: e,
      stackTrace: stackTrace,
      code: e.code,
    );
  }

  static AppException _mapFirebase(
    FirebaseException e,
    StackTrace? stackTrace,
  ) {
    // FirebaseException covers Firestore, Storage, Functions, etc.
    switch (e.code) {
      case 'permission-denied':
        return PermissionException(
          message: 'You do not have permission to access this information.',
          technicalMessage: e.message,
          cause: e,
          stackTrace: stackTrace,
          code: e.code,
        );
      case 'not-found':
        return NotFoundException(
          message: 'The requested information could not be found.',
          technicalMessage: e.message,
          cause: e,
          stackTrace: stackTrace,
          code: e.code,
        );
      case 'unavailable':
        return NetworkException(
          message:
              'Unable to reach the service. Check your connection and try again.',
          technicalMessage: e.message,
          cause: e,
          stackTrace: stackTrace,
          code: e.code,
        );
      case 'deadline-exceeded':
        return TimeoutException(
          message:
              'The request timed out. Check your connection and try again.',
          technicalMessage: e.message,
          cause: e,
          stackTrace: stackTrace,
          code: e.code,
        );
      case 'invalid-argument':
        return ValidationException(
          message: 'Please check the information and try again.',
          technicalMessage: e.message,
          cause: e,
          stackTrace: stackTrace,
          code: e.code,
        );
      case 'failed-precondition':
        return ValidationException(
          message: 'This action is not available right now.',
          technicalMessage: e.message,
          cause: e,
          stackTrace: stackTrace,
          code: e.code,
        );
      case 'resource-exhausted':
        return RateLimitException(
          message: 'Too many requests. Please wait a moment and try again.',
          technicalMessage: e.message,
          cause: e,
          stackTrace: stackTrace,
          code: e.code,
        );
      case 'already-exists':
        return ConflictException(
          message: 'This information already exists.',
          technicalMessage: e.message,
          cause: e,
          stackTrace: stackTrace,
          code: e.code,
        );
      case 'unauthenticated':
        return AuthException(
          message: 'Your session has expired. Please sign in and try again.',
          technicalMessage: e.message,
          cause: e,
          stackTrace: stackTrace,
          code: e.code,
        );
      case 'cancelled':
        return UnknownException(
          message: 'This request was cancelled. Please try again.',
          technicalMessage: e.message,
          cause: e,
          stackTrace: stackTrace,
          code: e.code,
        );
      default:
        if (e.plugin == 'firebase_storage') {
          return UploadException(
            message: 'Something went wrong',
            technicalMessage: e.message,
            cause: e,
            stackTrace: stackTrace,
            code: e.code,
          );
        }
        return ServerException(
          message: 'Something went wrong',
          technicalMessage: e.message,
          cause: e,
          stackTrace: stackTrace,
          code: e.code,
        );
    }
  }

  /// Convenience for Riverpod / AsyncValue error builders.
  static String userMessage(Object? error) {
    if (error == null) return 'Something went wrong';
    final mapped = map(error);
    return mapped.message.isNotEmpty ? mapped.message : 'Something went wrong';
  }
}
