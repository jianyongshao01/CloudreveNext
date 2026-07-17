import 'dart:convert';
import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:dio/dio.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Sync settings keys
class SyncKeys {
  static const enabled = 'sync_enabled';
  static const includeVideos = 'sync_include_videos';
  static const lastSyncTime = 'sync_last_sync_time';
  static const syncedAssetIds = 'sync_synced_asset_ids';
  static const syncedFileNames = 'sync_synced_filenames';
}

enum SyncStatus { idle, scanning, uploading, paused, error }

enum SyncFileStatus { pending, uploading, completed, failed }

class SyncFileItem {
  final String name;
  final SyncFileStatus status;
  final String? error;

  const SyncFileItem({
    required this.name,
    this.status = SyncFileStatus.pending,
    this.error,
  });

  SyncFileItem copyWith({SyncFileStatus? status, String? error}) {
    return SyncFileItem(
      name: name,
      status: status ?? this.status,
      error: error ?? this.error,
    );
  }
}

class SyncState {
  final SyncStatus status;
  final int totalToSync;
  final int syncedCount;
  final String? currentFileName;
  final double progress;
  final String? errorMessage;
  final DateTime? lastSyncTime;
  final List<SyncFileItem> files;

  const SyncState({
    this.status = SyncStatus.idle,
    this.totalToSync = 0,
    this.syncedCount = 0,
    this.currentFileName,
    this.progress = 0,
    this.errorMessage,
    this.lastSyncTime,
    this.files = const [],
  });

  SyncState copyWith({
    SyncStatus? status,
    int? totalToSync,
    int? syncedCount,
    String? currentFileName,
    double? progress,
    String? errorMessage,
    DateTime? lastSyncTime,
    List<SyncFileItem>? files,
  }) {
    return SyncState(
      status: status ?? this.status,
      totalToSync: totalToSync ?? this.totalToSync,
      syncedCount: syncedCount ?? this.syncedCount,
      currentFileName: currentFileName ?? this.currentFileName,
      progress: progress ?? this.progress,
      errorMessage: errorMessage ?? this.errorMessage,
      lastSyncTime: lastSyncTime ?? this.lastSyncTime,
      files: files ?? this.files,
    );
  }
}

class SyncService {
  final Dio _dio;
  final SharedPreferences _prefs;
  bool _isCancelled = false;
  String? _cachedPolicyId;
  String? _cachedDeviceName;

  SyncService(this._dio, this._prefs);

  bool get isEnabled => _prefs.getBool(SyncKeys.enabled) ?? false;
  bool get includeVideos => _prefs.getBool(SyncKeys.includeVideos) ?? true;

  Future<String> getDeviceName() async {
    if (_cachedDeviceName != null) return _cachedDeviceName!;
    try {
      final deviceInfo = DeviceInfoPlugin();
      if (Platform.isIOS) {
        final iosInfo = await deviceInfo.iosInfo;
        final model = iosInfo.utsname.machine;
        _cachedDeviceName = model.replaceAll(RegExp(r',\d+$'), '');
      } else {
        final androidInfo = await deviceInfo.androidInfo;
        _cachedDeviceName = androidInfo.model;
      }
    } catch (e) {
      _cachedDeviceName = 'UnknownDevice';
    }
    print('[SYNC] Device: $_cachedDeviceName');
    return _cachedDeviceName!;
  }

  Future<String> getBaseDir() async {
    final name = await getDeviceName();
    return '手机备份-$name';
  }

  Future<String> getPhotoDir() async {
    final base = await getBaseDir();
    return '$base/照片';
  }

  Future<String> getVideoDir() async {
    final base = await getBaseDir();
    return '$base/视频';
  }

  /// cloudreve:// URI versions (for file operations like create folder)
  Future<String> getPhotoDirUri() async {
    final dir = await getPhotoDir();
    return 'cloudreve://my/$dir';
  }

  Future<String> getVideoDirUri() async {
    final dir = await getVideoDir();
    return 'cloudreve://my/$dir';
  }

  Set<String> getSyncedAssetIds() {
    final jsonStr = _prefs.getString(SyncKeys.syncedAssetIds);
    if (jsonStr == null || jsonStr.isEmpty) return {};
    try {
      return Set.from((jsonDecode(jsonStr) as List).cast<String>());
    } catch (_) {
      return {};
    }
  }

  Set<String> getSyncedFileNames() {
    final jsonStr = _prefs.getString(SyncKeys.syncedFileNames);
    if (jsonStr == null || jsonStr.isEmpty) return {};
    try {
      return Set.from((jsonDecode(jsonStr) as List).cast<String>());
    } catch (_) {
      return {};
    }
  }

  Future<void> recordSyncedAsset(String assetId, String fileName) async {
    final ids = getSyncedAssetIds();
    ids.add(assetId);
    await _prefs.setString(SyncKeys.syncedAssetIds, jsonEncode(ids.toList()));

    final names = getSyncedFileNames();
    names.add(fileName);
    await _prefs.setString(SyncKeys.syncedFileNames, jsonEncode(names.toList()));
  }

  Future<List<AssetEntity>> findNewAssets() async {
    // Use getPermissionState() instead of requestPermissionExtend() to avoid
    // consuming the one-time iOS permission dialog. The UI layer should have
    // already requested permission before calling this method.
    final permission = await PhotoManager.getPermissionState(
      requestOption: const PermissionRequestOption(),
    );
    print('[SYNC] Permission state: ${permission.toString()}');
    if (!permission.isAuth) {
      throw Exception('需要相册访问权限，请在设置中允许');
    }

    final albums = await PhotoManager.getAssetPathList(
      type: includeVideos ? RequestType.common : RequestType.image,
    );
    print('[SYNC] Found ${albums.length} albums');

    final List<AssetEntity> allAssets = [];
    for (final album in albums) {
      if (album.isAll) {
        final assetCount = await album.assetCountAsync;
        print('[SYNC] Total assets in library: $assetCount');
        if (assetCount == 0) break;
        final assets = await album.getAssetListRange(start: 0, end: assetCount);
        allAssets.addAll(assets);
        break;
      }
    }

    // Get already-synced file names to skip
    final syncedNames = getSyncedFileNames();

    // Filter: skip already synced and filter by type
    final filtered = <AssetEntity>[];
    for (final asset in allAssets) {
      if (!includeVideos && asset.type == AssetType.video) continue;

      // Check if this asset was already synced by filename
      String fileName = asset.title ?? '';
      if (fileName.contains('/')) fileName = fileName.split('/').last;
      if (fileName.isEmpty || !fileName.contains('.')) {
        final ext = asset.type == AssetType.video ? '.mp4' : '.jpg';
        fileName = 'IMG_${asset.id}$ext';
      }
      fileName = fileName.replaceAll(RegExp(r'[/\\]'), '_');

      if (!syncedNames.contains(fileName)) {
        filtered.add(asset);
      }
    }

    print('[SYNC] New assets to sync: ${filtered.length} (skipped ${allAssets.length - filtered.length} already synced)');
    return filtered.reversed.toList();
  }

  Future<String> _getPolicyId() async {
    if (_cachedPolicyId != null && _cachedPolicyId!.isNotEmpty) {
      return _cachedPolicyId!;
    }
    try {
      final response = await _dio.get(
        'api/v4/file',
        queryParameters: {'uri': 'cloudreve://my/'},
      );
      final data = response.data;
      print('[SYNC] Policy response: $data');
      if (data is Map<String, dynamic> && data['code'] == 0) {
        final inner = data['data'] as Map<String, dynamic>? ?? {};
        final policy = (inner['storage_policy'] ?? inner['policy'])
            as Map<String, dynamic>?;
        _cachedPolicyId = policy?['id']?.toString() ?? '';
        if (_cachedPolicyId!.isNotEmpty) {
          print('[SYNC] Policy ID: $_cachedPolicyId');
          return _cachedPolicyId!;
        }
      }
    } catch (e) {
      print('[SYNC] Get policy error: $e');
    }
    _cachedPolicyId = '1';
    return '1';
  }

  Future<void> _ensureDirectory(String dirUri) async {
    print('[SYNC] Creating dir: $dirUri');
    final response = await _dio.post('api/v4/file/create', data: {
      'type': 'folder',
      'uri': dirUri,
      'error_on_conflict': false,
    });
    print('[SYNC] Create dir response: ${response.data}');
  }

  Future<void> uploadAsset(AssetEntity asset) async {
    final file = await asset.loadFile();
    if (file == null || !await file.exists()) {
      throw Exception('无法读取文件');
    }

    final isVideo = asset.type == AssetType.video;
    final targetDirUri = isVideo ? await getVideoDirUri() : await getPhotoDirUri();

    String fileName = asset.title ?? '';
    // iOS may return paths like "UUID/L0/001.jpg" — extract only the filename
    if (fileName.contains('/')) {
      fileName = fileName.split('/').last;
    }
    if (fileName.isEmpty || !fileName.contains('.')) {
      final ext = isVideo ? '.mp4' : '.jpg';
      fileName = 'IMG_${asset.id}$ext';
    }
    // Sanitize: remove any remaining path separators
    fileName = fileName.replaceAll(RegExp(r'[/\\]'), '_');

    // Full file URI: cloudreve://my/手机备份-iPhone13/照片/filename.jpg
    final fileUri = '${targetDirUri.endsWith('/') ? targetDirUri : '$targetDirUri/'}$fileName';

    final fileSize = await file.length();
    print('[SYNC] ═══ Upload: $fileName (${_fmtSize(fileSize)}) → $fileUri');

    // Ensure directory exists
    try {
      await _ensureDirectory(targetDirUri);
    } catch (e) {
      print('[SYNC] Dir create note: $e');
    }

    // Create upload session — v4 uses 'uri' (full file path), NOT 'path'/'name'
    print('[SYNC] PUT api/v4/file/upload: uri=$fileUri, size=$fileSize');
    Map<String, dynamic>? initData;
    try {
      final initResponse = await _dio.put(
        'api/v4/file/upload',
        data: {
          'uri': fileUri,
          'size': fileSize,
          'last_modified': file.lastModifiedSync().millisecondsSinceEpoch,
        },
        options: Options(
          followRedirects: false,
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      initData = initResponse.data is Map<String, dynamic> ? initResponse.data : null;
      print('[SYNC] Init response (${initResponse.statusCode}): $initData');
    } on DioException catch (e) {
      // Check if the error response contains "Object existed"
      final errData = e.response?.data;
      final errMsg = errData is Map<String, dynamic>
          ? (errData['msg']?.toString() ?? '')
          : e.message ?? '';
      if (errMsg.contains('Object existed') || errMsg.contains('already exists') || errMsg.contains('已存在')) {
        print('[SYNC] File already exists on server: $fileName, marking as synced');
        await recordSyncedAsset(asset.id, fileName);
        return;
      }
      rethrow;
    }

    if (initData == null || initData['code'] != 0) {
      final msg = initData?['msg']?.toString() ?? initData?['error']?.toString() ?? 'Unknown';
      // If the file already exists on the server, treat as success
      if (msg.contains('Object existed') || msg.contains('already exists') || msg.contains('已存在')) {
        print('[SYNC] File already exists on server: $fileName, marking as synced');
        await recordSyncedAsset(asset.id, fileName);
        return;
      }
      print('[SYNC] Init FAILED: $msg');
      throw Exception('创建上传会话失败: $msg');
    }

    final sessionData = initData['data'] as Map<String, dynamic>? ?? {};
    final sessionId = sessionData['session_id']?.toString() ?? '';
    if (sessionId.isEmpty) {
      throw Exception('session_id 为空');
    }

    // Use chunk_size from server (0 = single upload, no chunking needed)
    final serverChunkSize = sessionData['chunk_size'] as int? ?? 0;
    final effectiveChunkSize = serverChunkSize > 0 ? serverChunkSize : fileSize;
    final totalChunks = (fileSize / effectiveChunkSize).ceil();
    print('[SYNC] Session=$sessionId, chunks=$totalChunks, chunkSize=${_fmtSize(effectiveChunkSize)}');

    // Upload chunks
    for (int i = 0; i < totalChunks; i++) {
      if (_isCancelled) {
        try {
          await _dio.delete('api/v4/file/upload',
              data: {'session_id': sessionId, 'uri': fileUri});
        } catch (_) {}
        throw Exception('已取消');
      }

      final start = i * effectiveChunkSize;
      final end = (start + effectiveChunkSize > fileSize) ? fileSize : start + effectiveChunkSize;
      final chunkLength = end - start;

      final chunkResp = await _dio.post(
        'api/v4/file/upload/$sessionId/$i',
        data: file.openRead(start, end),
        options: Options(
          headers: {Headers.contentLengthHeader: chunkLength},
          followRedirects: false,
          validateStatus: (status) => status != null && status < 400,
        ),
      );
      print('[SYNC] Chunk ${i + 1}/$totalChunks → code=${(chunkResp.data as Map?)?['code']}');
    }

    await recordSyncedAsset(asset.id, fileName);
    print('[SYNC] ✓ $fileName done');
  }

  Future<void> runSync(void Function(SyncState) onStateChange) async {
    _isCancelled = false;

    try {
      onStateChange(const SyncState(status: SyncStatus.scanning));

      final assets = await findNewAssets();
      if (assets.isEmpty) {
        onStateChange(const SyncState(
          status: SyncStatus.idle,
          lastSyncTime: null,
        ));
        return;
      }

      // Build initial file list
      final fileList = assets
          .map((a) => SyncFileItem(name: a.title ?? a.id))
          .toList();

      onStateChange(SyncState(
        status: SyncStatus.uploading,
        totalToSync: assets.length,
        files: fileList,
      ));

      int synced = 0;
      var currentFiles = List<SyncFileItem>.from(fileList);

      for (int idx = 0; idx < assets.length; idx++) {
        if (_isCancelled) break;

        final asset = assets[idx];
        final title = asset.title ?? asset.id;

        // Mark current as uploading
        currentFiles[idx] = currentFiles[idx].copyWith(status: SyncFileStatus.uploading);
        onStateChange(SyncState(
          status: SyncStatus.uploading,
          totalToSync: assets.length,
          syncedCount: synced,
          currentFileName: title,
          progress: assets.isNotEmpty ? synced / assets.length : 0,
          files: currentFiles,
        ));

        try {
          await uploadAsset(asset);
          synced++;
          currentFiles[idx] = currentFiles[idx].copyWith(status: SyncFileStatus.completed);
          await _prefs.setString(SyncKeys.lastSyncTime, DateTime.now().toIso8601String());
        } catch (e) {
          print('[SYNC] Error: $e');
          currentFiles[idx] = currentFiles[idx].copyWith(
            status: SyncFileStatus.failed,
            error: e.toString(),
          );
          if (_isCancelled) break;
        }

        onStateChange(SyncState(
          status: SyncStatus.uploading,
          totalToSync: assets.length,
          syncedCount: synced,
          currentFileName: title,
          progress: assets.isNotEmpty ? (synced + 1) / assets.length : 0,
          files: currentFiles,
        ));
      }

      onStateChange(SyncState(
        status: SyncStatus.idle,
        totalToSync: assets.length,
        syncedCount: synced,
        progress: 1.0,
        lastSyncTime: DateTime.now(),
        files: currentFiles,
      ));
    } catch (e) {
      print('[SYNC] Fatal: $e');
      onStateChange(SyncState(
        status: SyncStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  void cancelSync() {
    _isCancelled = true;
  }

  String _fmtSize(int bytes) {
    if (bytes < 1024) return '${bytes}B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)}KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)}MB';
  }
}
