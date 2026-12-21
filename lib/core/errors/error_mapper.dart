import 'dart:async' as async;
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';

import 'app_exception.dart';

/// Converts thrown values into predictable exceptions with safe UI messages.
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
    FirebaseAuthException error,
    StackTrace? stackTrace,
  ) {
    switch (error.code) {
      case 'invalid-verification-code':
        return ValidationException(
          message: 'The OTP is incorrect. Try again.',
          technicalMessage: '${error.code}: ${error.message}',
          cause: error,
          stackTrace: stackTrace,
          code: error.code,
        );
      case 'session-expired':
        return ValidationException(
          message: 'This OTP has expired. Request a new code and try again.',
          technicalMessage: '${error.code}: ${error.message}',
          cause: error,
          stackTrace: stackTrace,
          code: error.code,
        );
      case 'invalid-phone-number':
        return ValidationException(
          message: 'Enter a valid mobile number with its country code.',
          technicalMessage: '${error.code}: ${error.message}',
          cause: error,
          stackTrace: stackTrace,
          code: error.code,
        );
      case 'too-many-requests':
        return RateLimitException(
          message:
              'Firebase temporarily blocked OTP requests from this device. '
              'This can happen during development and does not necessarily mean '
              'you made too many attempts. Wait before retrying; for web, use a '
              'deployed Firebase-authorized domain.',
          technicalMessage: '${error.code}: ${error.message}',
          cause: error,
          stackTrace: stackTrace,
          code: error.code,
        );
      case 'network-request-failed':
      case 'web-network-request-failed':
        return NetworkException(
          message:
              'No internet connection. Check your connection and try again.',
          technicalMessage: '${error.code}: ${error.message}',
          cause: error,
          stackTrace: stackTrace,
          code: error.code,
        );
      case 'internal-error':
        return NetworkException(
          message: 'Phone verification could not connect to the service. Check '
              'your internet connection and try again.',
          technicalMessage: '${error.code}: ${error.message}',
          cause: error,
          stackTrace: stackTrace,
          code: error.code,
        );
      case 'quota-exceeded':
        return RateLimitException(
          message:
              'SMS verification is temporarily unavailable. Try again later.',
          technicalMessage: '${error.code}: ${error.message}',
          cause: error,
          stackTrace: stackTrace,
          code: error.code,
        );
      case 'app-not-authorized':
      case 'missing-client-identifier':
        return AuthException(
          message: 'Unable to verify this app. Please try again later.',
          technicalMessage: '${error.code}: ${error.message}',
          cause: error,
          stackTrace: stackTrace,
          code: error.code,
        );
      case 'cancelled':
      case 'canceled':
        return AuthException(
          message:
              'Phone verification was cancelled. Request a new OTP and try again.',
          technicalMessage: '${error.code}: ${error.message}',
          cause: error,
          stackTrace: stackTrace,
          code: error.code,
        );
      case 'user-disabled':
        return AuthException(
          message: 'This account is inactive. Contact an administrator.',
          technicalMessage: '${error.code}: ${error.message}',
          cause: error,
          stackTrace: stackTrace,
          code: error.code,
        );
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return AuthException(
          message: 'The sign-in details could not be verified.',
          technicalMessage: '${error.code}: ${error.message}',
          cause: error,
          stackTrace: stackTrace,
          code: error.code,
        );
      default:
        return AuthException(
          message:
              'Phone verification could not be completed. Please try again.',
          technicalMessage: '${error.code}: ${error.message}',
          cause: error,
          stackTrace: stackTrace,
          code: error.code,
        );
    }
  }

  static AppException _mapFirebase(
    FirebaseException error,
    StackTrace? stackTrace,
  ) {
    if (error.plugin == 'firebase_storage' &&
        error.code == 'retry-limit-exceeded') {
      return NetworkException(
        message: 'The upload could not complete. Check your internet '
            'connection and try again.',
        technicalMessage: error.message,
        cause: error,
        stackTrace: stackTrace,
        code: error.code,
      );
    }

    switch (error.code) {
      case 'permission-denied':
        return PermissionException(
          message: 'You do not have permission to access this information.',
          technicalMessage: error.message,
          cause: error,
          stackTrace: stackTrace,
          code: error.code,
        );
      case 'not-found':
        return NotFoundException(
          message: 'The requested information could not be found.',
          technicalMessage: error.message,
          cause: error,
          stackTrace: stackTrace,
          code: error.code,
        );
      case 'unavailable':
        return NetworkException(
          message: 'No internet connection or the service is temporarily '
              'unavailable. Check your connection and try again.',
          technicalMessage: error.message,
          cause: error,
          stackTrace: stackTrace,
          code: error.code,
        );
      case 'deadline-exceeded':
        return TimeoutException(
          message:
              'The request timed out. Check your connection and try again.',
          technicalMessage: error.message,
          cause: error,
          stackTrace: stackTrace,
          code: error.code,
        );
      case 'invalid-argument':
        return ValidationException(
          message: 'Please check the information and try again.',
          technicalMessage: error.message,
          cause: error,
          stackTrace: stackTrace,
          code: error.code,
        );
      case 'failed-precondition':
        return ValidationException(
          message: 'This action is not available right now.',
          technicalMessage: error.message,
          cause: error,
          stackTrace: stackTrace,
          code: error.code,
        );
      case 'resource-exhausted':
        return RateLimitException(
          message: 'Too many requests. Please wait a moment and try again.',
          technicalMessage: error.message,
          cause: error,
          stackTrace: stackTrace,
          code: error.code,
        );
      case 'already-exists':
        return ConflictException(
          message: 'This information already exists.',
          technicalMessage: error.message,
          cause: error,
          stackTrace: stackTrace,
          code: error.code,
        );
      case 'unauthenticated':
        return AuthException(
          message: 'Your session has expired. Please sign in and try again.',
          technicalMessage: error.message,
          cause: error,
          stackTrace: stackTrace,
          code: error.code,
        );
      case 'cancelled':
        return UnknownException(
          message: 'This request was cancelled. Please try again.',
          technicalMessage: error.message,
          cause: error,
          stackTrace: stackTrace,
          code: error.code,
        );
      default:
        if (error.plugin == 'firebase_storage') {
          return UploadException(
            message: 'Something went wrong',
            technicalMessage: error.message,
            cause: error,
            stackTrace: stackTrace,
            code: error.code,
          );
        }
        return ServerException(
          message: 'Something went wrong',
          technicalMessage: error.message,
          cause: error,
          stackTrace: stackTrace,
          code: error.code,
        );
    }
  }

  static String userMessage(Object? error) {
    if (error == null) return 'Something went wrong';
    final mapped = map(error);
    return mapped.message.isNotEmpty ? mapped.message : 'Something went wrong';
  }
}
