import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:cloudreve_flutter/features/server_config/domain/entities/server_config.dart';

class ServerConfigLocalDatasource {
  static const _urlKey = 'server_config_url';
  static const _portKey = 'server_config_port';

  final SharedPreferences _prefs;

  ServerConfigLocalDatasource(this._prefs);

  Future<void> saveConfig(String url, String port) async {
    await _prefs.setString(_urlKey, url);
    await _prefs.setString(_portKey, port);
  }

  ServerConfig? getConfig() {
    final url = _prefs.getString(_urlKey);
    final port = _prefs.getString(_portKey);
    if (url == null || url.isEmpty || port == null || port.isEmpty) {
      return null;
    }
    return ServerConfig(url: url, port: port);
  }

  Future<void> clearConfig() async {
    await _prefs.remove(_urlKey);
    await _prefs.remove(_portKey);
  }

  Map<String, String>? getConfigAsMap() {
    final config = getConfig();
    if (config == null) return null;
    return {'url': config.url, 'port': config.port};
  }

  String encodeConfig(String url, String port) {
    return jsonEncode({'url': url, 'port': port});
  }
}
