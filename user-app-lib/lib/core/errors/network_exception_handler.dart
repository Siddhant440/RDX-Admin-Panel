import 'dart:async';
import 'dart:io';

import 'app_exception.dart';
import 'error_mapper.dart';

/// Thin helper around common network failure shapes.
/// Prefer [ErrorMapper.map] in most call sites.
class NetworkExceptionHandler {
  const NetworkExceptionHandler._();

  static bool isNetworkError(Object error) {
    if (error is NetworkException || error is TimeoutException) return true;
    if (error is SocketException) return true;
    if (error is TimeoutException) return true;
    if (error is HttpException) return true;
    return false;
  }

  static AppException toAppException(Object error, [StackTrace? st]) {
    return ErrorMapper.map(error, st);
  }
}
