import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/api/dio_provider.dart';
import '../../../../core/exceptions.dart';
import '../../../../core/network/cookie_interceptor.dart';
import '../../../../services/cookie_service.dart';
import '../../domain/entities/storage_quota.dart';
import '../../domain/entities/user_info.dart';

final userRemoteDataSourceProvider = Provider<UserRemoteDataSource>((ref) {
  final dio = ref.watch(dioProvider);
  final cookieService = ref.watch(cookieServiceProvider);
  return UserRemoteDataSource(dio, cookieService);
});

class UserRemoteDataSource {
  final Dio dio;
  final CookieService cookieService;

  UserRemoteDataSource(this.dio, this.cookieService);

  Future<String> _getBaseUrl() async {
    final url = await cookieService.getServerUrl();
    final port = await cookieService.getServerPort();
    if (url == null || url.isEmpty) {
      throw const ServerException(message: '服务器地址未配置');
    }
    if (port != null && port.isNotEmpty) {
      return '$url:$port';
    }
    return url;
  }

  Future<StorageQuota> getStorageQuota() async {
    try {
      final response = await dio.get('api/v4/user/capacity');
      final data = response.data;

      if (data['code'] == 0) {
        return StorageQuota.fromJson(data['data'] as Map<String, dynamic>);
      }
      throw Exception(data['msg'] ?? 'Failed to fetch storage quota');
    } on DioException catch (e) {
      if (CookieInterceptor.isTokenExpiredError(e)) {
        throw const ServerException(message: '登录已失效');
      }
      throw Exception('Network error: ${e.message}');
    }
  }

  Future<UserInfo> getUserInfo(String userId) async {
    try {
      final response = await dio.get('api/v4/user/info/$userId');
      final data = response.data as Map<String, dynamic>;

      final code = data['code'] as int?;
      if (code != 0) {
        final msg = data['msg'] as String? ?? '获取用户信息失败';
        throw ServerException(message: msg, code: code);
      }

      final userJson = data['data'] as Map<String, dynamic>;
      final baseUrl = await _getBaseUrl();
      return UserInfo.fromJson(userJson, baseUrl: baseUrl);
    } on DioException catch (e) {
      if (CookieInterceptor.isTokenExpiredError(e)) {
        throw const ServerException(message: '登录已失效');
      }
      throw ServerException(
        message: '获取用户信息失败: ${e.message ?? '未知错误'}',
      );
    }
  }

  String getAvatarUrl(String userId, String baseUrl) {
    return '$baseUrl/api/v4/user/avatar/$userId';
  }
}
