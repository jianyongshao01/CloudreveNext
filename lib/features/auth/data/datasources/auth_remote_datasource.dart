import 'package:dio/dio.dart';

import 'package:cloudreve_flutter/core/exceptions.dart';
import 'package:cloudreve_flutter/core/network/cookie_interceptor.dart';
import 'package:cloudreve_flutter/core/services/device_service.dart';
import 'package:cloudreve_flutter/features/auth/data/models/site_config_model.dart';
import 'package:cloudreve_flutter/features/auth/data/models/user_model.dart';
import 'package:cloudreve_flutter/features/auth/domain/entities/captcha.dart';
import 'package:cloudreve_flutter/features/auth/domain/entities/site_config.dart';
import 'package:cloudreve_flutter/features/auth/domain/entities/user.dart';
import 'package:cloudreve_flutter/services/cookie_service.dart';

class AuthRemoteDatasource {
  final Dio _dio;
  final CookieService _cookieService;
  final DeviceService _deviceService;

  AuthRemoteDatasource({
    required Dio dio,
    required CookieService cookieService,
    required DeviceService deviceService,
  })  : _dio = dio,
        _cookieService = cookieService,
        _deviceService = deviceService;

  Future<String> _getBaseUrl() async {
    final url = await _cookieService.getServerUrl();
    final port = await _cookieService.getServerPort();
    if (url == null || url.isEmpty) {
      throw const ServerException(message: '服务器地址未配置');
    }
    if (port != null && port.isNotEmpty) {
      return '$url:$port';
    }
    return url;
  }

  Future<Map<String, String>> _buildHeaders() async {
    return <String, String>{
      'Content-Type': 'application/json',
      'User-Agent': await _deviceService.getUserAgent(),
      'X-Device-ID': await _deviceService.getDeviceIdHeader(),
    };
  }

  void _checkResponse(Map<String, dynamic> json) {
    final code = json['code'] as int?;
    if (code != 0) {
      final msg = _friendlyErrorMessage(code ?? -1, json['msg'] as String?);
      throw ServerException(message: msg, code: code);
    }
  }

  /// Map known error codes to user-friendly Chinese messages.
  String _friendlyErrorMessage(int code, String? serverMsg) {
    switch (code) {
      case 40026:
        return '验证码不正确';
      case 40027:
        return '验证码已过期，请刷新';
      case 40001:
        return '邮箱或密码不正确';
      case 40002:
        return '账号已被禁用';
      case 40003:
        return '邮箱或密码不正确';
      case 403:
        return '无权限访问';
      case 401:
        return '登录已失效，请重新登录';
      default:
        // If server provides a meaningful message, use it; otherwise generic
        if (serverMsg != null && serverMsg.isNotEmpty && serverMsg.length < 50) {
          return serverMsg;
        }
        return '操作失败 (错误码: $code)';
    }
  }

  Future<SiteConfig> getSiteConfig() async {
    try {
      final baseUrl = await _getBaseUrl();
      final response = await _dio.get(
        '$baseUrl/api/v4/site/config/login',
        options: Options(headers: await _buildHeaders()),
      );

      final json = response.data as Map<String, dynamic>;
      _checkResponse(json);

      final data = json['data'] as Map<String, dynamic>;
      return SiteConfigModel.fromJson(data);
    } on DioException catch (e) {
      if (CookieInterceptor.isTokenExpiredError(e)) {
        throw const ServerException(message: '登录已失效');
      }
      throw ServerException(
        message: '网络请求失败: ${e.message ?? '未知错误'}',
      );
    }
  }

  Future<Captcha> getCaptcha() async {
    try {
      final baseUrl = await _getBaseUrl();
      final response = await _dio.get(
        '$baseUrl/api/v4/site/captcha',
        options: Options(headers: await _buildHeaders()),
      );

      final json = response.data as Map<String, dynamic>;
      _checkResponse(json);

      final data = json['data'] as Map<String, dynamic>;
      final image = data['image'] as String?;
      final ticket = data['ticket'] as String?;

      if (image == null || image.isEmpty || ticket == null || ticket.isEmpty) {
        throw const ServerException(message: '验证码获取失败：响应数据不完整');
      }

      return Captcha(imageBase64: image, ticket: ticket);
    } on DioException catch (e) {
      if (CookieInterceptor.isTokenExpiredError(e)) {
        throw const ServerException(message: '登录已失效');
      }
      throw ServerException(
        message: '验证码获取失败: ${e.message ?? '未知错误'}',
      );
    }
  }

  Future<User> login(
    String email,
    String password, {
    String? captchaCode,
    String? captchaTicket,
  }) async {
    try {
      final baseUrl = await _getBaseUrl();
      final body = <String, dynamic>{
        'email': email,
        'Password': password,
      };
      if (captchaCode != null && captchaCode.isNotEmpty) {
        body['captcha'] = captchaCode;
      }
      if (captchaTicket != null && captchaTicket.isNotEmpty) {
        body['ticket'] = captchaTicket;
      }

      final response = await _dio.post(
        '$baseUrl/api/v4/session/token',
        data: body,
        options: Options(
          headers: await _buildHeaders(),
        ),
      );

      final json = response.data as Map<String, dynamic>;
      _checkResponse(json);

      final data = json['data'] as Map<String, dynamic>;

      // v4 API: extract Bearer token from response
      final tokenData = data['token'] as Map<String, dynamic>?;
      if (tokenData != null) {
        final accessToken = tokenData['access_token'] as String?;
        final refreshToken = tokenData['refresh_token'] as String?;
        if (accessToken != null && accessToken.isNotEmpty) {
          await _cookieService.saveToken(accessToken);
        }
        if (refreshToken != null && refreshToken.isNotEmpty) {
          await _cookieService.saveRefreshToken(refreshToken);
        }
      }

      // Also check for Set-Cookie headers (backward compatibility)
      final setCookieHeaders = response.headers['set-cookie'];
      if (setCookieHeaders != null && setCookieHeaders.isNotEmpty) {
        final cookieStr = setCookieHeaders
            .map((c) => c.split(';').first)
            .join('; ');
        await _cookieService.saveCookie(cookieStr);
      }

      // Parse user info from response
      final userJson = data['user'] as Map<String, dynamic>?;
      if (userJson != null) {
        return UserModel.fromJson(userJson);
      }

      // If no user data in response, fetch it
      final user = await getCurrentUser();
      if (user == null) {
        throw const ServerException(message: '登录成功但获取用户信息失败');
      }
      return user;
    } on DioException catch (e) {
      if (CookieInterceptor.isTokenExpiredError(e)) {
        throw const ServerException(message: '登录已失效');
      }
      if (e.response != null) {
        final json = e.response!.data;
        if (json is Map<String, dynamic>) {
          final code = json['code'] as int?;
          final msg = _friendlyErrorMessage(code ?? 0, json['msg'] as String?);
          throw ServerException(message: msg, code: code);
        }
      }
      throw ServerException(
        message: '网络请求失败: ${e.message ?? '未知错误'}',
      );
    }
  }

  Future<void> register(
    String email,
    String password, {
    String? captchaCode,
  }) async {
    try {
      final baseUrl = await _getBaseUrl();
      final body = <String, dynamic>{
        'email': email,
        'Password': password,
      };
      if (captchaCode != null && captchaCode.isNotEmpty) {
        body['captchaCode'] = captchaCode;
      }

      final response = await _dio.post(
        '$baseUrl/api/v4/user',
        data: body,
        options: Options(
          headers: await _buildHeaders(),
        ),
      );

      final json = response.data as Map<String, dynamic>;
      _checkResponse(json);
    } on DioException catch (e) {
      if (CookieInterceptor.isTokenExpiredError(e)) {
        throw const ServerException(message: '登录已失效');
      }
      if (e.response != null) {
        final json = e.response!.data;
        if (json is Map<String, dynamic>) {
          final code = json['code'] as int?;
          final msg = _friendlyErrorMessage(code ?? 0, json['msg'] as String?);
          throw ServerException(message: msg, code: code);
        }
      }
      throw ServerException(
        message: '网络请求失败: ${e.message ?? '未知错误'}',
      );
    }
  }

  Future<void> resetPassword(String email, {String? captchaCode}) async {
    try {
      final baseUrl = await _getBaseUrl();
      final body = <String, dynamic>{
        'email': email,
      };
      if (captchaCode != null && captchaCode.isNotEmpty) {
        body['captchaCode'] = captchaCode;
      }

      final response = await _dio.post(
        '$baseUrl/api/v4/user/reset',
        data: body,
        options: Options(
          headers: await _buildHeaders(),
        ),
      );

      final json = response.data as Map<String, dynamic>;
      _checkResponse(json);
    } on DioException catch (e) {
      if (CookieInterceptor.isTokenExpiredError(e)) {
        throw const ServerException(message: '登录已失效');
      }
      if (e.response != null) {
        final json = e.response!.data;
        if (json is Map<String, dynamic>) {
          final code = json['code'] as int?;
          final msg = _friendlyErrorMessage(code ?? 0, json['msg'] as String?);
          throw ServerException(message: msg, code: code);
        }
      }
      throw ServerException(
        message: '网络请求失败: ${e.message ?? '未知错误'}',
      );
    }
  }

  Future<User?> getCurrentUser() async {
    try {
      final baseUrl = await _getBaseUrl();

      // First check if we have a stored token
      final hasToken = await _cookieService.hasToken();
      if (!hasToken) {
        // Check for legacy cookie
        final cookie = await _cookieService.getCookie();
        if (cookie == null || cookie.isEmpty) return null;
      }

      final response = await _dio.get(
        '$baseUrl/api/v4/site/config/login',
        options: Options(headers: await _buildHeaders()),
      );

      final json = response.data as Map<String, dynamic>;
      _checkResponse(json);

      final data = json['data'] as Map<String, dynamic>;
      if (data['user'] == null) return null;

      final userJson = data['user'] as Map<String, dynamic>;
      final user = UserModel.fromJson(userJson);
      if (user.anonymous) return null;
      return user;
    } on DioException catch (e) {
      if (CookieInterceptor.isTokenExpiredError(e)) {
        throw const ServerException(message: '登录已失效');
      }
      throw ServerException(
        message: '获取用户信息失败: ${e.message ?? '未知错误'}',
      );
    }
  }
}
