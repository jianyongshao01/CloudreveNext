import 'dart:io';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:device_info_plus/device_info_plus.dart';
import '../../../../core/api/dio_provider.dart';

class SyncFab extends ConsumerStatefulWidget {
  final String currentPath; // cloudreve:// URI of current directory
  final VoidCallback? onRefresh; // callback to refresh parent directory

  const SyncFab({super.key, required this.currentPath, this.onRefresh});

  @override
  ConsumerState<SyncFab> createState() => _SyncFabState();
}

class _SyncFabState extends ConsumerState<SyncFab>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  bool _isOpen = false;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  void _toggle() {
    if (_isOpen) {
      _animController.reverse();
    } else {
      _animController.forward();
    }
    setState(() => _isOpen = !_isOpen);
  }

  void _close() {
    if (_isOpen) {
      _animController.reverse();
      setState(() => _isOpen = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // Menu items
        if (_isOpen) ...[
          _buildMenuItem(
            icon: Icons.create_new_folder_outlined,
            label: '新建文件夹',
            onTap: () {
              _close();
              _showNewFolderDialog();
            },
          ),
          const SizedBox(height: 8),
          _buildMenuItem(
            icon: Icons.upload_file_outlined,
            label: '上传文件',
            onTap: () {
              _close();
              _uploadFile();
            },
          ),
          const SizedBox(height: 8),
          _buildMenuItem(
            icon: Icons.photo_outlined,
            label: '上传照片',
            onTap: () {
              _close();
              _uploadFromGallery(AssetType.image);
            },
          ),
          const SizedBox(height: 8),
          _buildMenuItem(
            icon: Icons.videocam_outlined,
            label: '上传视频',
            onTap: () {
              _close();
              _uploadFromGallery(AssetType.video);
            },
          ),
          const SizedBox(height: 12),
        ],

        // FAB button
        FloatingActionButton(
          onPressed: _toggle,
          backgroundColor: theme.colorScheme.primary,
          child: AnimatedBuilder(
            animation: _animController,
            builder: (context, child) {
              return Transform.rotate(
                angle: _animController.value * 0.75, // 45 degrees
                child: child,
              );
            },
            child: const Icon(Icons.add, color: Colors.white),
          ),
        ),
      ],
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.15),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Text(label, style: const TextStyle(fontSize: 14)),
          ),
          const SizedBox(width: 12),
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.secondaryContainer,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.15),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Center(
              child: Icon(icon, size: 22),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Actions ─────────────────────────────────────────────

  Future<bool> _isAndroid13OrAbove() async {
    if (!Platform.isAndroid) return false;
    // Android 13 = API 33
    final deviceInfo = await DeviceInfoPlugin().androidInfo;
    return deviceInfo.version.sdkInt >= 33;
  }

  Future<void> _showiOSPermissionDeniedDialog() async {
    if (!mounted) return;
    final shouldOpenSettings = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('需要相册权限'),
        content: const Text(
          '请在 iPhone 设置中允许访问照片：\n\n'
          '设置 → 隐私与安全性 → 照片 → Cloudreve\n\n'
          '选择"所有照片"或"完全访问"。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('去设置'),
          ),
        ],
      ),
    );
    if (shouldOpenSettings == true) {
      await openAppSettings();
    }
  }

  void _showNewFolderDialog() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('新建文件夹'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: '请输入文件夹名称',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () async {
              final name = controller.text.trim();
              if (name.isEmpty) return;
              Navigator.pop(ctx);
              await _createFolder(name);
            },
            child: const Text('创建'),
          ),
        ],
      ),
    );
  }

  Future<void> _createFolder(String name) async {
    try {
      final dio = ref.read(dioProvider);
      // Construct URI for new folder
      final parentUri = widget.currentPath;
      final newFolderUri = parentUri.endsWith('/')
          ? '$parentUri$name'
          : '$parentUri/$name';

      await dio.post('api/v4/file/create', data: {
        'type': 'folder',
        'uri': newFolderUri,
        'error_on_conflict': true,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('文件夹 "$name" 创建成功')),
        );
      }
      widget.onRefresh?.call();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('创建失败: $e')),
        );
      }
    }
  }

  Future<void> _uploadFile() async {
    try {
      // Pick files using file_picker
      final result = await FilePicker.platform.pickFiles(
        type: FileType.any,
        allowMultiple: true,
      );

      if (result == null || result.files.isEmpty) return;

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('正在上传 ${result.files.length} 个文件...')),
        );
      }

      final dio = ref.read(dioProvider);
      int success = 0;

      for (final file in result.files) {
        try {
          final filePath = file.path;
          if (filePath == null) continue;

          final fileName = file.name;
          final fileSize = file.size;

          // Construct full file URI
          final dirPath = widget.currentPath;
          final fileUri = '${dirPath.endsWith('/') ? dirPath : '$dirPath/'}$fileName';

          // Create upload session
          print('[FAB] PUT upload: uri=$fileUri, size=$fileSize');
          final initResp = await dio.put(
            'api/v4/file/upload',
            data: {
              'uri': fileUri,
              'size': fileSize,
              'last_modified': File(filePath).lastModifiedSync().millisecondsSinceEpoch,
            },
            options: Options(
              followRedirects: false,
              validateStatus: (status) => status != null && status < 400,
            ),
          );

          final initData = initResp.data;
          print('[FAB] Init response: $initData');
          if (initData is! Map || initData['code'] != 0) {
            throw Exception(initData?['msg'] ?? '上传失败');
          }

          final sessionData = initData['data'] as Map<String, dynamic>? ?? {};
          final sessionId = sessionData['session_id']?.toString() ?? '';
          final serverChunkSize = sessionData['chunk_size'] as int? ?? 0;
          final chunkSize = serverChunkSize > 0 ? serverChunkSize : fileSize;
          final totalChunks = (fileSize / chunkSize).ceil();

          final ioFile = File(filePath);
          for (int i = 0; i < totalChunks; i++) {
            final start = i * chunkSize;
            final end = (start + chunkSize > fileSize) ? fileSize : start + chunkSize;
            await dio.post(
              'api/v4/file/upload/$sessionId/$i',
              data: ioFile.openRead(start, end),
              options: Options(
                headers: {Headers.contentLengthHeader: end - start},
                followRedirects: false,
                validateStatus: (status) => status != null && status < 400,
              ),
            );
          }
          print('[FAB] ✓ $fileName uploaded');
          success++;
        } catch (e) {
          print('[FAB] Upload error for ${file.name}: $e');
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('上传完成: $success/${result.files.length} 个文件')),
        );
      }
      if (success > 0) {
        widget.onRefresh?.call();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('上传失败: $e')),
        );
      }
    }
  }

  Future<void> _uploadFromGallery(AssetType type) async {
    try {
      // Request permission using permission_handler for better control.
      // Always request BOTH photos and videos so that PhotoManager (used by
      // auto-sync) won't trigger a second permission prompt later.
      if (Platform.isAndroid) {
        if (await _isAndroid13OrAbove()) {
          final photoStatus = await Permission.photos.request();
          final videoStatus = await Permission.videos.request();
          if (!photoStatus.isGranted || !videoStatus.isGranted) {
            if (!mounted) return;
            final shouldOpenSettings = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('需要权限'),
                content: const Text('需要访问媒体文件的权限。请在设置中允许访问照片和视频。'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('取消'),
                  ),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('去设置'),
                  ),
                ],
              ),
            );
            if (shouldOpenSettings == true) {
              await openAppSettings();
            }
            return;
          }
        } else {
          final status = await Permission.storage.request();
          if (!status.isGranted) {
            if (!mounted) return;
            final shouldOpenSettings = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('需要权限'),
                content: const Text('需要访问媒体文件的权限。请在设置中允许访问照片和视频。'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('取消'),
                  ),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('去设置'),
                  ),
                ],
              ),
            );
            if (shouldOpenSettings == true) {
              await openAppSettings();
            }
            return;
          }
        }
      } else {
        // iOS: Use photo_manager's permission system directly
        // This uses PHPhotoLibrary which properly triggers the native iOS dialog
        final pmPermission = await PhotoManager.requestPermissionExtend();
        if (!pmPermission.isAuth) {
          if (!mounted) return;
          // Show dialog with iOS-specific instructions
          await _showiOSPermissionDeniedDialog();
          return;
        }
      }

      final requestType =
          type == AssetType.video ? RequestType.video : RequestType.image;
      final albums = await PhotoManager.getAssetPathList(type: requestType);

      if (albums.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(type == AssetType.video ? '暂无视频' : '暂无照片')),
          );
        }
        return;
      }

      // Show selection dialog
      if (!mounted) return;
      final selected = await _showAssetPicker(albums, type);
      if (selected == null || selected.isEmpty) return;

      // Upload selected assets
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('正在上传 ${selected.length} 个文件...')),
        );
      }

      final dio = ref.read(dioProvider);
      int success = 0;
      for (final asset in selected) {
        try {
          await _uploadSingleAsset(dio, asset);
          success++;
        } catch (e) {
          print('[FAB] Upload error: $e');
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('上传完成: $success/${selected.length} 个文件')),
        );
      }
      if (success > 0) {
        widget.onRefresh?.call();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('上传失败: $e')),
        );
      }
    }
  }

  Future<List<AssetEntity>?> _showAssetPicker(
      List<AssetPathEntity> albums, AssetType type) async {
    // Get assets from the first (All) album
    final album = albums.first;
    final count = await album.assetCountAsync;
    if (count == 0) return null;

    final assets = await album.getAssetListRange(start: 0, end: count);
    if (!mounted) return null;

    final selected = <AssetEntity>[];

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: Text(type == AssetType.video ? '选择视频' : '选择照片'),
            content: SizedBox(
              width: double.maxFinite,
              height: 400,
              child: GridView.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 4,
                  mainAxisSpacing: 4,
                ),
                itemCount: assets.length,
                itemBuilder: (ctx, i) {
                  final asset = assets[i];
                  final isSelected = selected.contains(asset);
                  return GestureDetector(
                    onTap: () {
                      setDialogState(() {
                        if (isSelected) {
                          selected.remove(asset);
                        } else {
                          selected.add(asset);
                        }
                      });
                    },
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        AssetEntityImage(
                          asset,
                          fit: BoxFit.cover,
                          width: 100,
                          height: 100,
                        ),
                        if (isSelected)
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.blue.withOpacity(0.3),
                              border: Border.all(color: Colors.blue, width: 2),
                            ),
                            child: const Center(
                              child: Icon(Icons.check_circle,
                                  color: Colors.blue, size: 28),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('取消'),
              ),
              ElevatedButton(
                onPressed: selected.isEmpty
                    ? null
                    : () => Navigator.pop(ctx, selected),
                child: Text('上传 (${selected.length})'),
              ),
            ],
          );
        },
      ),
    );

    return selected.isEmpty ? null : selected;
  }

  Future<void> _uploadSingleAsset(Dio dio, AssetEntity asset) async {
    final file = await asset.loadFile();
    if (file == null) throw Exception('无法读取文件');

    final isVideo = asset.type == AssetType.video;
    String fileName = asset.title ?? '';
    // iOS may return paths like "UUID/L0/001.jpg" — extract only the filename
    if (fileName.contains('/')) {
      fileName = fileName.split('/').last;
    }
    if (fileName.isEmpty || !fileName.contains('.')) {
      fileName = '${isVideo ? 'VID' : 'IMG'}_${asset.id}${isVideo ? '.mp4' : '.jpg'}';
    }
    fileName = fileName.replaceAll(RegExp(r'[/\\]'), '_');

    final fileSize = await file.length();

    // Construct full file URI
    final dirPath = widget.currentPath; // e.g. cloudreve://my/
    final fileUri = '${dirPath.endsWith('/') ? dirPath : '$dirPath/'}$fileName';

    // Create upload session — v4 uses 'uri' (full file path)
    print('[FAB] PUT upload: uri=$fileUri, size=$fileSize');
    final initResp = await dio.put(
      'api/v4/file/upload',
      data: {
        'uri': fileUri,
        'size': fileSize,
        'last_modified': file.lastModifiedSync().millisecondsSinceEpoch,
      },
      options: Options(
        followRedirects: false,
        validateStatus: (status) => status != null && status < 400,
      ),
    );

    final initData = initResp.data;
    print('[FAB] Init response: $initData');
    if (initData is! Map || initData['code'] != 0) {
      throw Exception(initData?['msg'] ?? '上传失败');
    }

    final sessionData = initData['data'] as Map<String, dynamic>? ?? {};
    final sessionId = sessionData['session_id']?.toString() ?? '';
    final serverChunkSize = sessionData['chunk_size'] as int? ?? 0;
    final chunkSize = serverChunkSize > 0 ? serverChunkSize : fileSize;
    final totalChunks = (fileSize / chunkSize).ceil();

    for (int i = 0; i < totalChunks; i++) {
      final start = i * chunkSize;
      final end = (start + chunkSize > fileSize) ? fileSize : start + chunkSize;
      await dio.post(
        'api/v4/file/upload/$sessionId/$i',
        data: file.openRead(start, end),
        options: Options(
          headers: {Headers.contentLengthHeader: end - start},
          followRedirects: false,
          validateStatus: (status) => status != null && status < 400,
        ),
      );
    }
    print('[FAB] ✓ $fileName uploaded');
  }
}

/// Widget to display an AssetEntity as an image
class AssetEntityImage extends StatelessWidget {
  final AssetEntity asset;
  final BoxFit fit;
  final double width;
  final double height;

  const AssetEntityImage(
    this.asset, {
    super.key,
    this.fit = BoxFit.cover,
    this.width = 100,
    this.height = 100,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: asset.thumbnailDataWithSize(
        const ThumbnailSize(200, 200),
      ),
      builder: (context, snapshot) {
        if (snapshot.hasData && snapshot.data != null) {
          return Image.memory(
            snapshot.data!,
            fit: fit,
            width: width,
            height: height,
          );
        }
        return Container(
          color: Colors.grey[200],
          width: width,
          height: height,
          child: const Icon(Icons.image, color: Colors.grey),
        );
      },
    );
  }
}
