import 'package:cloudreve_flutter/core/exceptions.dart';

class ServerFailure {
  final String message;
  final int? code;

  const ServerFailure({required this.message, this.code});

  factory ServerFailure.fromException(Exception e) {
    if (e is ServerException) {
      return ServerFailure(message: e.message, code: e.code);
    } else if (e is NetworkException) {
      return ServerFailure(message: e.message);
    } else if (e is CacheException) {
      return ServerFailure(message: e.message);
    }
    return ServerFailure(message: e.toString());
  }

  @override
  String toString() => 'ServerFailure(code: $code, message: $message)';
}
