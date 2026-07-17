import 'dart:io';
import 'dart:math';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Device identification service.
/// Generates a persistent unique device ID and provides platform-specific
/// User-Agent strings so the Cloudreve server can distinguish different devices.
class DeviceService {
  static const _storage = FlutterSecureStorage();
  static const _deviceIdKey = 'device_id';
  static final _random = Random.secure();

  String? _cachedUserAgent;
  String? _cachedDeviceId;

  /// Generate a UUID v4-like string.
  static String _generateUuid() {
    final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
    // Set version 4
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    // Set variant 10xx
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20, 32)}';
  }

  /// Get or generate a persistent unique device ID.
  /// Stored in secure storage so it survives app restarts.
  Future<String> getDeviceId() async {
    if (_cachedDeviceId != null) return _cachedDeviceId!;

    var id = await _storage.read(key: _deviceIdKey);
    if (id == null || id.isEmpty) {
      id = _generateUuid();
      await _storage.write(key: _deviceIdKey, value: id);
    }
    _cachedDeviceId = id;
    return id;
  }

  /// Build a platform-specific User-Agent string.
  /// Examples:
  ///   MyCloudreveApp-Android/1.1 (PGT110; Android 16)
  ///   MyCloudreveApp-iOS/1.1 (iPhone15,2; iOS 18.7)
  Future<String> getUserAgent() async {
    if (_cachedUserAgent != null) return _cachedUserAgent!;

    try {
      final deviceInfo = DeviceInfoPlugin();

      if (Platform.isAndroid) {
        final info = await deviceInfo.androidInfo;
        final ua = 'MyCloudreveApp-Android/1.1 (${info.model}; Android ${info.version.release})';
        _cachedUserAgent = ua;
        return ua;
      } else if (Platform.isIOS) {
        final info = await deviceInfo.iosInfo;
        final ua = 'MyCloudreveApp-iOS/1.1 (${info.model}; iOS ${info.systemVersion})';
        _cachedUserAgent = ua;
        return ua;
      }
    } catch (e) {
      print('[DeviceService] Failed to get device info: $e');
    }

    // Fallback
    final ua = 'MyCloudreveApp/1.1 (${Platform.operatingSystem})';
    _cachedUserAgent = ua;
    return ua;
  }

  /// Get the device ID prefix for X-Device-ID header.
  /// Format: {platform}-{uuid}
  Future<String> getDeviceIdHeader() async {
    final id = await getDeviceId();
    final platform = Platform.isAndroid ? 'Android' : (Platform.isIOS ? 'iOS' : 'Other');
    return '$platform-$id';
  }
}
