import 'dart:convert';
import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';
import 'package:cloudreve_flutter/core/services/device_service.dart';

/// Top-level callback for Workmanager background sync.
/// MUST be a top-level function (not a closure or method).
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    print('[BG-SYNC] Starting background task: $taskName');
    try {
      await _runBackgroundSync();
      print('[BG-SYNC] Background sync completed');
      return true;
    } catch (e) {
      print('[BG-SYNC] Background sync failed: $e');
      return false;
    }
  });
}

const _taskName = 'cloudreve_auto_sync';

/// Schedule periodic background sync (minimum 15 minutes on Android, ~30min on iOS).
Future<void> scheduleBackgroundSync() async {
  await Workmanager().registerPeriodicTask(
    _taskName,
    _taskName,
    frequency: const Duration(minutes: 15),
    constraints: Constraints(
      networkType: NetworkType.connected,
    ),
    existingWorkPolicy: ExistingWorkPolicy.replace,
    initialDelay: const Duration(seconds: 10),
  );
  print('[BG-SYNC] Periodic sync scheduled');
}

/// Cancel background sync.
Future<void> cancelBackgroundSync() async {
  await Workmanager().cancelByUniqueName(_taskName);
  print('[BG-SYNC] Background sync cancelled');
}

/// Run sync in background isolate.
Future<void> _runBackgroundSync() async {
  final prefs = await SharedPreferences.getInstance();

  // Check if sync is enabled
  final enabled = prefs.getBool('sync_enabled') ?? false;
  if (!enabled) {
    print('[BG-SYNC] Sync not enabled, skipping');
    return;
  }

  final includeVideos = prefs.getBool('sync_include_videos') ?? true;

  // Get server config
  final serverUrl = prefs.getString('server_url') ?? '';
  final serverPort = prefs.getString('server_port') ?? '';
  if (serverUrl.isEmpty) {
    print('[BG-SYNC] No server configured');
    return;
  }
  final baseUrl = serverPort.isNotEmpty ? '$serverUrl:$serverPort' : serverUrl;

  // Get auth token from secure storage
  const secureStorage = FlutterSecureStorage();
  final token = await secureStorage.read(key: 'access_token');
  if (token == null || token.isEmpty) {
    print('[BG-SYNC] No auth token');
    return;
  }

  // Create Dio instance
  final dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 60),
    sendTimeout: const Duration(seconds: 60),
    followRedirects: false,
    validateStatus: (s) => s != null && s < 400,
  ));

  // Get device identification
  final deviceService = DeviceService();
  final userAgent = await deviceService.getUserAgent();
  final deviceId = await deviceService.getDeviceIdHeader();

  dio.interceptors.add(_BgAuthInterceptor(baseUrl, token, userAgent, deviceId));

  // Get device name
  String deviceName = 'UnknownDevice';
  try {
    final deviceInfo = DeviceInfoPlugin();
    if (Platform.isIOS) {
      final iosInfo = await deviceInfo.iosInfo;
      deviceName = iosInfo.utsname.machine.replaceAll(RegExp(r',\d+$'), '');
    } else {
      final androidInfo = await deviceInfo.androidInfo;
      deviceName = androidInfo.model;
    }
  } catch (_) {}

  final baseDir = '手机备份-$deviceName';
  final photoDirUri = 'cloudreve://my/$baseDir/照片';
  final videoDirUri = 'cloudreve://my/$baseDir/视频';

  // Get synced file names to skip
  Set<String> syncedNames = {};
  final namesJson = prefs.getString('sync_synced_filenames');
  if (namesJson != null && namesJson.isNotEmpty) {
    try {
      syncedNames = Set.from((jsonDecode(namesJson) as List).cast<String>());
    } catch (_) {}
  }

  // Check permission state without triggering the iOS dialog
  final permission = await PhotoManager.getPermissionState(
    requestOption: const PermissionRequestOption(),
  );
  if (!permission.isAuth) {
    print('[BG-SYNC] No photo permission, skipping');
    return;
  }

  final albums = await PhotoManager.getAssetPathList(
    type: includeVideos ? RequestType.common : RequestType.image,
  );

  List<AssetEntity> allAssets = [];
  for (final album in albums) {
    if (album.isAll) {
      final count = await album.assetCountAsync;
      if (count > 0) {
        allAssets = await album.getAssetListRange(start: 0, end: count);
      }
      break;
    }
  }

  // Filter: only new assets (not already synced)
  final newAssets = <AssetEntity>[];
  for (final asset in allAssets.reversed) {
    if (!includeVideos && asset.type == AssetType.video) continue;
    String fileName = asset.title ?? '';
    if (fileName.contains('/')) fileName = fileName.split('/').last;
    if (fileName.isEmpty || !fileName.contains('.')) {
      final ext = asset.type == AssetType.video ? '.mp4' : '.jpg';
      fileName = 'IMG_${asset.id}$ext';
    }
    fileName = fileName.replaceAll(RegExp(r'[/\\]'), '_');
    if (!syncedNames.contains(fileName)) {
      newAssets.add(asset);
    }
  }

  if (newAssets.isEmpty) {
    print('[BG-SYNC] No new files to sync');
    return;
  }

  print('[BG-SYNC] Found ${newAssets.length} new files to sync');

  // Ensure directories exist
  for (final dirUri in [photoDirUri, videoDirUri]) {
    try {
      await dio.post('$baseUrl/api/v4/file/create', data: {
        'type': 'folder',
        'uri': dirUri,
        'error_on_conflict': false,
      });
    } catch (_) {}
  }

  // Upload each asset
  int uploaded = 0;
  for (final asset in newAssets) {
    try {
      final file = await asset.loadFile();
      if (file == null || !await file.exists()) continue;

      final isVideo = asset.type == AssetType.video;
      final targetDirUri = isVideo ? videoDirUri : photoDirUri;

      String fileName = asset.title ?? '';
      if (fileName.contains('/')) fileName = fileName.split('/').last;
      if (fileName.isEmpty || !fileName.contains('.')) {
        final ext = isVideo ? '.mp4' : '.jpg';
        fileName = 'IMG_${asset.id}$ext';
      }
      fileName = fileName.replaceAll(RegExp(r'[/\\]'), '_');

      final fileUri = '${targetDirUri.endsWith('/') ? targetDirUri : '$targetDirUri/'}$fileName';
      final fileSize = await file.length();

      // Create upload session
      Map<String, dynamic>? initData;
      try {
        final initResp = await dio.put('$baseUrl/api/v4/file/upload', data: {
          'uri': fileUri,
          'size': fileSize,
          'last_modified': file.lastModifiedSync().millisecondsSinceEpoch,
        }, options: Options(
          validateStatus: (status) => status != null && status < 500,
        ));
        initData = initResp.data is Map<String, dynamic> ? initResp.data : null;
      } on DioException catch (e) {
        final errData = e.response?.data;
        final errMsg = errData is Map<String, dynamic>
            ? (errData['msg']?.toString() ?? '')
            : e.message ?? '';
        if (errMsg.contains('Object existed') || errMsg.contains('already exists') || errMsg.contains('已存在')) {
          syncedNames.add(fileName);
          final ids = prefs.getString('sync_synced_asset_ids');
          Set<String> idSet = {};
          if (ids != null && ids.isNotEmpty) {
            try { idSet = Set.from((jsonDecode(ids) as List).cast<String>()); } catch (_) {}
          }
          idSet.add(asset.id);
          await prefs.setString('sync_synced_asset_ids', jsonEncode(idSet.toList()));
          await prefs.setString('sync_synced_filenames', jsonEncode(syncedNames.toList()));
          uploaded++;
          print('[BG-SYNC] ✓ $fileName already exists on server, marked as synced');
          continue;
        }
        print('[BG-SYNC] Upload session error: $e');
        continue;
      }
      if (initData is! Map<String, dynamic> || initData['code'] != 0) {
        // If file already exists on server, treat as success and record as synced
        final msg = initData?['msg']?.toString() ?? '';
        if (msg.contains('Object existed') || msg.contains('already exists') || msg.contains('已存在')) {
          syncedNames.add(fileName);
          final ids = prefs.getString('sync_synced_asset_ids');
          Set<String> idSet = {};
          if (ids != null && ids.isNotEmpty) {
            try { idSet = Set.from((jsonDecode(ids) as List).cast<String>()); } catch (_) {}
          }
          idSet.add(asset.id);
          await prefs.setString('sync_synced_asset_ids', jsonEncode(idSet.toList()));
          await prefs.setString('sync_synced_filenames', jsonEncode(syncedNames.toList()));
          uploaded++;
          print('[BG-SYNC] ✓ $fileName already exists on server, marked as synced');
          continue;
        }
        continue;
      }

      final sessionData = initData['data'] as Map<String, dynamic>? ?? {};
      final sessionId = sessionData['session_id']?.toString() ?? '';
      if (sessionId.isEmpty) continue;

      final chunkSize = sessionData['chunk_size'] as int? ?? 0;
      final effectiveChunkSize = chunkSize > 0 ? chunkSize : fileSize;
      final totalChunks = (fileSize / effectiveChunkSize).ceil();

      for (int i = 0; i < totalChunks; i++) {
        final start = i * effectiveChunkSize;
        final end = (start + effectiveChunkSize > fileSize) ? fileSize : start + effectiveChunkSize;
        final chunkLength = end - start;

        await dio.post('$baseUrl/api/v4/file/upload/$sessionId/$i',
          data: file.openRead(start, end),
          options: Options(headers: {Headers.contentLengthHeader: chunkLength}),
        );
      }

      // Record synced file
      syncedNames.add(fileName);
      final ids = prefs.getString('sync_synced_asset_ids');
      Set<String> idSet = {};
      if (ids != null && ids.isNotEmpty) {
        try { idSet = Set.from((jsonDecode(ids) as List).cast<String>()); } catch (_) {}
      }
      idSet.add(asset.id);
      await prefs.setString('sync_synced_asset_ids', jsonEncode(idSet.toList()));
      await prefs.setString('sync_synced_filenames', jsonEncode(syncedNames.toList()));

      uploaded++;
      print('[BG-SYNC] ✓ $fileName ($uploaded/${newAssets.length})');
    } catch (e) {
      print('[BG-SYNC] Upload error: $e');
    }
  }

  await prefs.setString('sync_last_sync_time', DateTime.now().toIso8601String());
  print('[BG-SYNC] Done: $uploaded/${newAssets.length} files uploaded');
}

/// Simple auth interceptor for background Dio.
class _BgAuthInterceptor extends Interceptor {
  final String baseUrl;
  final String token;
  final String userAgent;
  final String deviceId;

  _BgAuthInterceptor(this.baseUrl, this.token, this.userAgent, this.deviceId);

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (!options.path.startsWith('http')) {
      final path = options.path.startsWith('/') ? options.path.substring(1) : options.path;
      options.path = '$baseUrl/$path';
    }
    options.headers['Authorization'] = 'Bearer $token';
    options.headers['User-Agent'] = userAgent;
    options.headers['X-Device-ID'] = deviceId;
    handler.next(options);
  }
}
