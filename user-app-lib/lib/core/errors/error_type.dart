/// Categories used by [AppException] and the error logger.
enum ErrorType {
  network,
  server,
  auth,
  validation,
  database,
  cache,
  permission,
  notFound,
  conflict,
  timeout,
  rateLimit,
  upload,
  payment,
  parsing,
  unknown,
}
