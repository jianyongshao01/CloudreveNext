import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CookieService {
  static const _storage = FlutterSecureStorage();
  static const _cookieKey = 'auth_cookie';
  static const _accessTokenKey = 'access_token';
  static const _refreshTokenKey = 'refresh_token';
  static const _serverUrlKey = 'server_url';
  static const _serverPortKey = 'server_port';

  // Save/load auth cookie (legacy v3 support)

  Future<void> saveCookie(String cookie) async {
    await _storage.write(key: _cookieKey, value: cookie);
  }

  Future<String?> getCookie() async {
    return await _storage.read(key: _cookieKey);
  }

  Future<void> clearCookie() async {
    await _storage.delete(key: _cookieKey);
  }

  // Save/load Bearer token (v4 API)

  Future<void> saveToken(String token) async {
    await _storage.write(key: _accessTokenKey, value: token);
  }

  Future<String?> getToken() async {
    return await _storage.read(key: _accessTokenKey);
  }

  Future<void> saveRefreshToken(String token) async {
    await _storage.write(key: _refreshTokenKey, value: token);
  }

  Future<String?> getRefreshToken() async {
    return await _storage.read(key: _refreshTokenKey);
  }

  Future<void> clearTokens() async {
    await _storage.delete(key: _accessTokenKey);
    await _storage.delete(key: _refreshTokenKey);
  }

  Future<bool> hasToken() async {
    final token = await getToken();
    return token != null && token.isNotEmpty;
  }

  // Clear all auth data
  Future<void> clearAll() async {
    await clearCookie();
    await clearTokens();
  }

  // Save/load server config

  Future<void> saveServerConfig(String url, String port) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_serverUrlKey, url);
    await prefs.setString(_serverPortKey, port);
  }

  Future<String?> getServerUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_serverUrlKey);
  }

  Future<String?> getServerPort() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_serverPortKey);
  }

  Future<bool> hasServerConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final url = prefs.getString(_serverUrlKey);
    final port = prefs.getString(_serverPortKey);
    return url != null && url.isNotEmpty && port != null && port.isNotEmpty;
  }
}
