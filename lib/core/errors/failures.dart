/// Base class for all failures in the application.
abstract class Failure {
  final String message;

  const Failure(this.message);

  @override
  String toString() => message;
}

/// Failure caused by a server-side error (non-zero API response code).
class ServerFailure extends Failure {
  final int code;

  const ServerFailure(this.code, String message) : super(message);

  @override
  String toString() => 'ServerFailure(code: $code, message: $message)';
}

/// Failure caused by network connectivity issues.
class NetworkFailure extends Failure {
  const NetworkFailure([String message = '网络连接不可用，请检查网络设置']) : super(message);

  @override
  String toString() => 'NetworkFailure(message: $message)';
}

/// Failure caused by local cache / database errors.
class CacheFailure extends Failure {
  const CacheFailure([String message = '本地缓存读取失败']) : super(message);

  @override
  String toString() => 'CacheFailure(message: $message)';
}

/// Failure caused by authentication issues (401, expired session, etc.).
class AuthFailure extends Failure {
  const AuthFailure([String message = '登录已过期，请重新登录']) : super(message);

  @override
  String toString() => 'AuthFailure(message: $message)';
}
