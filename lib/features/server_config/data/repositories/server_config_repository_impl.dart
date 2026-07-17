import 'package:dio/dio.dart';

import 'package:cloudreve_flutter/features/server_config/domain/entities/server_config.dart';
import 'package:cloudreve_flutter/features/server_config/domain/repositories/server_config_repository.dart';
import 'package:cloudreve_flutter/features/server_config/data/datasources/server_config_local_datasource.dart';
import 'package:cloudreve_flutter/services/cookie_service.dart';

class ServerConfigRepositoryImpl implements ServerConfigRepository {
  final ServerConfigLocalDatasource _localDatasource;
  final CookieService _cookieService;
  final Dio _dio;

  ServerConfigRepositoryImpl({
    required ServerConfigLocalDatasource localDatasource,
    required CookieService cookieService,
    Dio? dio,
  })  : _localDatasource = localDatasource,
        _cookieService = cookieService,
        _dio = dio ?? Dio();

  @override
  Future<bool> testConnection(String url, String port) async {
    try {
      final baseUrl = '$url:$port';
      final response = await _dio.get(
        '$baseUrl/static/img/favicon.ico',
        options: Options(
          responseType: ResponseType.bytes,
          followRedirects: true,
          validateStatus: (status) => status != null && status < 400,
        ),
      ).timeout(const Duration(seconds: 10));
      return response.statusCode != null &&
          response.statusCode! >= 200 &&
          response.statusCode! < 400;
    } on DioException {
      return false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> saveConfig(String url, String port) async {
    await _localDatasource.saveConfig(url, port);
    await _cookieService.saveServerConfig(url, port);
  }

  @override
  Future<ServerConfig?> getConfig() async {
    var config = _localDatasource.getConfig();
    if (config != null) return config;

    final url = await _cookieService.getServerUrl();
    final port = await _cookieService.getServerPort();
    if (url != null && url.isNotEmpty && port != null && port.isNotEmpty) {
      config = ServerConfig(url: url, port: port);
      await _localDatasource.saveConfig(url, port);
      return config;
    }
    return null;
  }
}
