import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloudreve_flutter/services/cookie_service.dart';
import 'package:cloudreve_flutter/core/services/device_service.dart';

/// Callback type for token expiry notification.
/// Called when the server returns 401, indicating the token has expired.
typedef OnTokenExpired = void Function();

/// Dio interceptor that automatically manages authentication, base URL,
/// device identification headers, and token expiry handling for Cloudreve API.
class CookieInterceptor extends Interceptor {
  final CookieService _cookieService;
  final SharedPreferences _prefs;
  final DeviceService _deviceService;
  final OnTokenExpired? _onTokenExpired;

  /// Flag to prevent multiple simultaneous token expiry handlers.
  /// When multiple API calls fail at the same time (e.g. app resume),
  /// only the first one triggers the expiry flow.
  static bool _isHandling = false;

  CookieInterceptor(
    this._cookieService,
    this._prefs,
    this._deviceService, {
    OnTokenExpired? onTokenExpired,
  }) : _onTokenExpired = onTokenExpired;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    // If path is relative, construct the full URL directly
    final isRelative = !options.path.startsWith('http://') &&
        !options.path.startsWith('https://');
    if (isRelative) {
      final serverUrl = _prefs.getString('server_url') ?? '';
      final serverPort = _prefs.getString('server_port') ?? '';
      if (serverUrl.isNotEmpty) {
        final base = serverPort.isNotEmpty
            ? '$serverUrl:$serverPort'
            : serverUrl;
        // Remove leading slash from path to avoid double-slash
        final path = options.path.startsWith('/')
            ? options.path.substring(1)
            : options.path;
        options.path = '$base/$path';
      }
    }

    // Attach device identification headers
    try {
      options.headers['User-Agent'] = await _deviceService.getUserAgent();
      options.headers['X-Device-ID'] = await _deviceService.getDeviceIdHeader();
    } catch (e) {
      print('[DIO] Failed to set device headers: $e');
    }

    // Attach Bearer token (v4 API)
    final token = await _cookieService.getToken();
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    } else {
      final cookie = await _cookieService.getCookie();
      if (cookie != null && cookie.isNotEmpty) {
        options.headers['Cookie'] = cookie;
      }
    }

    print('[DIO] >>> ${options.method} ${options.uri}');
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) async {
    print('[DIO] <<< ${response.statusCode} ${response.requestOptions.uri}');

    // Check for token expiry in response body (Cloudreve returns HTTP 200 with code in body)
    final data = response.data;
    if (data is Map<String, dynamic>) {
      final code = data['code'] as int?;
      if (code == 401 || code == 403) {
        await _handleTokenExpiry();
        // Reject the response so calling code doesn't process the error body
        handler.reject(DioException(
          requestOptions: response.requestOptions,
          response: response,
          type: DioExceptionType.badResponse,
          message: 'Token expired',
        ));
        return;
      }
    }

    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    print('[DIO] ERROR: type=${err.type}, uri=${err.requestOptions.uri}');

    // If already handling token expiry, just pass through
    if (_isHandling) {
      handler.next(err);
      return;
    }

    // Check HTTP 401 status
    if (err.response?.statusCode == 401) {
      await _handleTokenExpiry();
      handler.next(err);
      return;
    }

    // Check response body for token expiry codes
    final data = err.response?.data;
    if (data is Map<String, dynamic>) {
      final code = data['code'] as int?;
      if (code == 401 || code == 403) {
        await _handleTokenExpiry();
        handler.next(err);
        return;
      }
    }

    handler.next(err);
  }

  /// Check if a DioException was caused by our token expiry handling.
  /// Used by datasource layer to avoid showing redundant error messages
  /// when the token expiry dialog is already being shown.
  static bool isTokenExpiredError(DioException e) {
    return _isHandling || e.message == 'Token expired';
  }

  Future<void> _handleTokenExpiry() async {
    if (_isHandling) return;
    _isHandling = true;

    print('[DIO] Token expired, clearing credentials and notifying user');
    await _cookieService.clearAll();
    _onTokenExpired?.call();

    // Reset flag after a delay to allow the dialog to show
    Future.delayed(const Duration(seconds: 3), () {
      _isHandling = false;
    });
  }
}
