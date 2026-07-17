import 'package:dio/dio.dart';
import '../constants/app_constants.dart';

/// Singleton Dio HTTP client configured for Cloudreve API.
class DioClient {
  static DioClient? _instance;
  late Dio _dio;
  String _baseUrl;

  DioClient._internal({String baseUrl = ''}) : _baseUrl = baseUrl {
    _dio = Dio(
      BaseOptions(
        baseUrl: _baseUrl,
        connectTimeout: const Duration(milliseconds: AppConstants.connectTimeout),
        receiveTimeout: const Duration(milliseconds: AppConstants.receiveTimeout),
        sendTimeout: const Duration(milliseconds: AppConstants.sendTimeout),
        contentType: 'application/json',
        headers: {'Accept': 'application/json'},
      ),
    );
  }

  /// Returns the singleton instance, creating it if necessary.
  static DioClient getInstance({String baseUrl = ''}) {
    _instance ??= DioClient._internal(baseUrl: baseUrl);
    return _instance!;
  }

  /// Returns the underlying [Dio] instance.
  Dio get dio => _dio;

  /// Updates the base URL for all subsequent requests.
  void updateBaseUrl(String baseUrl) {
    _baseUrl = baseUrl;
    _dio.options.baseUrl = baseUrl;
  }

  /// Returns the current base URL.
  String get baseUrl => _baseUrl;

  /// Adds an interceptor to the Dio instance.
  void addInterceptor(Interceptor interceptor) {
    _dio.interceptors.add(interceptor);
  }

  /// Adds multiple interceptors to the Dio instance.
  void addInterceptors(List<Interceptor> interceptors) {
    _dio.interceptors.addAll(interceptors);
  }

  /// Removes all interceptors.
  void clearInterceptors() {
    _dio.interceptors.clear();
  }
}
