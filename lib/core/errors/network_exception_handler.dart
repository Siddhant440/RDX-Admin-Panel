import 'dart:async' as async;
import 'dart:io';

import 'app_exception.dart';
import 'error_mapper.dart';

class NetworkExceptionHandler {
  const NetworkExceptionHandler._();

  static bool isNetworkError(Object error) {
    return error is NetworkException ||
        error is TimeoutException ||
        error is async.TimeoutException ||
        error is SocketException ||
        error is HttpException;
  }

  static AppException toAppException(Object error, [StackTrace? stackTrace]) {
    return ErrorMapper.map(error, stackTrace);
  }
}
