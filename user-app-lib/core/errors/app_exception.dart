import 'error_type.dart';

/// Base application exception.
///
/// User-facing text lives in [message]. Technical details stay in
/// [technicalMessage] / [cause] and must never be shown in the UI.
class AppException implements Exception {
  final String message;
  final String? technicalMessage;
  final ErrorType type;
  final Object? cause;
  final StackTrace? stackTrace;
  final String? code;

  const AppException({
    required this.message,
    this.technicalMessage,
    this.type = ErrorType.unknown,
    this.cause,
    this.stackTrace,
    this.code,
  });

  @override
  String toString() =>
      'AppException(type: $type, code: $code, message: $message)';
}

class NetworkException extends AppException {
  const NetworkException({
    super.message = 'Something went wrong',
    super.technicalMessage,
    super.cause,
    super.stackTrace,
    super.code,
  }) : super(type: ErrorType.network);
}

class ServerException extends AppException {
  const ServerException({
    super.message = 'Something went wrong',
    super.technicalMessage,
    super.cause,
    super.stackTrace,
    super.code,
  }) : super(type: ErrorType.server);
}

class AuthException extends AppException {
  const AuthException({
    super.message = 'Something went wrong',
    super.technicalMessage,
    super.cause,
    super.stackTrace,
    super.code,
  }) : super(type: ErrorType.auth);
}

class ValidationException extends AppException {
  const ValidationException({
    super.message = 'Something went wrong',
    super.technicalMessage,
    super.cause,
    super.stackTrace,
    super.code,
  }) : super(type: ErrorType.validation);
}

class DatabaseException extends AppException {
  const DatabaseException({
    super.message = 'Something went wrong',
    super.technicalMessage,
    super.cause,
    super.stackTrace,
    super.code,
  }) : super(type: ErrorType.database);
}

class CacheException extends AppException {
  const CacheException({
    super.message = 'Something went wrong',
    super.technicalMessage,
    super.cause,
    super.stackTrace,
    super.code,
  }) : super(type: ErrorType.cache);
}

class PermissionException extends AppException {
  const PermissionException({
    super.message = 'Something went wrong',
    super.technicalMessage,
    super.cause,
    super.stackTrace,
    super.code,
  }) : super(type: ErrorType.permission);
}

class NotFoundException extends AppException {
  const NotFoundException({
    super.message = 'Something went wrong',
    super.technicalMessage,
    super.cause,
    super.stackTrace,
    super.code,
  }) : super(type: ErrorType.notFound);
}

class ConflictException extends AppException {
  const ConflictException({
    super.message = 'Something went wrong',
    super.technicalMessage,
    super.cause,
    super.stackTrace,
    super.code,
  }) : super(type: ErrorType.conflict);
}

class TimeoutException extends AppException {
  const TimeoutException({
    super.message = 'Something went wrong',
    super.technicalMessage,
    super.cause,
    super.stackTrace,
    super.code,
  }) : super(type: ErrorType.timeout);
}

class RateLimitException extends AppException {
  const RateLimitException({
    super.message = 'Something went wrong',
    super.technicalMessage,
    super.cause,
    super.stackTrace,
    super.code,
  }) : super(type: ErrorType.rateLimit);
}

class UploadException extends AppException {
  const UploadException({
    super.message = 'Something went wrong',
    super.technicalMessage,
    super.cause,
    super.stackTrace,
    super.code,
  }) : super(type: ErrorType.upload);
}

class PaymentException extends AppException {
  const PaymentException({
    super.message = 'Something went wrong',
    super.technicalMessage,
    super.cause,
    super.stackTrace,
    super.code,
  }) : super(type: ErrorType.payment);
}

class ParsingException extends AppException {
  const ParsingException({
    super.message = 'Something went wrong',
    super.technicalMessage,
    super.cause,
    super.stackTrace,
    super.code,
  }) : super(type: ErrorType.parsing);
}

class UnknownException extends AppException {
  const UnknownException({
    super.message = 'Something went wrong',
    super.technicalMessage,
    super.cause,
    super.stackTrace,
    super.code,
  }) : super(type: ErrorType.unknown);
}
