/// Exception thrown when the server returns a non-zero code or HTTP error.
class ServerException implements Exception {
  final int code;
  final String message;

  const ServerException(this.code, this.message);

  @override
  String toString() => 'ServerException(code: $code, message: $message)';
}

/// Exception thrown when there is no network connectivity.
class NetworkException implements Exception {
  final String message;

  const NetworkException([this.message = '网络连接不可用']);

  @override
  String toString() => 'NetworkException(message: $message)';
}

/// Exception thrown when local cache or database operations fail.
class CacheException implements Exception {
  final String message;

  const CacheException([this.message = '缓存操作失败']);

  @override
  String toString() => 'CacheException(message: $message)';
}
