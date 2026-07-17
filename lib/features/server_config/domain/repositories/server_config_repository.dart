import 'package:cloudreve_flutter/features/server_config/domain/entities/server_config.dart';

abstract class ServerConfigRepository {
  Future<bool> testConnection(String url, String port);
  Future<void> saveConfig(String url, String port);
  Future<ServerConfig?> getConfig();
}
