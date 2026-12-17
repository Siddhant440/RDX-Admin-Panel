import 'dart:async' as async;
import 'dart:io';

import 'package:internet_connection_checker_plus/internet_connection_checker_plus.dart';

import 'app_exception.dart';
import 'error_mapper.dart';

class NetworkExceptionHandler {
  const NetworkExceptionHandler._();

  static const connectionCheckTimeout = Duration(milliseconds: 1200);

  static Future<void> ensureInternetAvailable({
    Future<bool> Function()? checkInternetAccess,
  }) async {
    try {
      final hasInternetAccess = await (checkInternetAccess ??
              () => InternetConnection().hasInternetAccess)
          .call()
          .timeout(connectionCheckTimeout);
      if (!hasInternetAccess) {
        throw const NetworkException(
          message:
              'No internet connection. Check your connection and try again.',
          code: 'no-internet',
        );
      }
    } on async.TimeoutException catch (error, stackTrace) {
      throw NetworkException(
        message:
            'Could not verify your internet connection. Check your connection and try again.',
        technicalMessage: error.message,
        cause: error,
        stackTrace: stackTrace,
        code: 'connection-check-timeout',
      );
    }
  }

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
