import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:photo_manager/photo_manager.dart';
import '../../../../core/services/background_permission_service.dart';
import '../providers/sync_provider.dart';
import '../../data/sync_service.dart';

class SyncSettingsScreen extends ConsumerStatefulWidget {
  const SyncSettingsScreen({super.key});

  @override
  ConsumerState<SyncSettingsScreen> createState() => _SyncSettingsScreenState();
}

class _SyncSettingsScreenState extends ConsumerState<SyncSettingsScreen> {
  bool _enabled = false;
  bool _includeVideos = true;
  String _deviceName = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final notifier = ref.read(syncStateProvider.notifier);
    final enabled = await notifier.getEnabled();
    final includeVideos = await notifier.getIncludeVideos();
    final deviceName = await notifier.getDeviceName();
    if (mounted) {
      setState(() {
        _enabled = enabled;
        _includeVideos = includeVideos;
        _deviceName = deviceName;
        _loading = false;
      });
    }
  }

  Future<bool> _ensurePermission() async {
    if (Platform.isAndroid) {
      final deviceInfo = await DeviceInfoPlugin().androidInfo;
      if (deviceInfo.version.sdkInt >= 33) {
        final photoStatus = await Permission.photos.request();
        final videoStatus = await Permission.videos.request();
        return photoStatus.isGranted && videoStatus.isGranted;
      } else {
        final status = await Permission.storage.request();
        return status.isGranted;
      }
    } else {
      // iOS: Use photo_manager's permission system directly
      // This uses PHPhotoLibrary which properly triggers the native iOS dialog
      final pmPermission = await PhotoManager.requestPermissionExtend();
      return pmPermission.isAuth;
    }
  }

  Future<void> _showPermissionDialog() async {
    if (!mounted) return;
    
    String content;
    if (Platform.isIOS) {
      content = '请在 iPhone 设置中允许访问照片：\n\n'
          '设置 → 隐私与安全性 → 照片 → Cloudreve\n\n'
          '选择"所有照片"或"完全访问"。';
    } else {
      content = '需要访问相册的权限才能进行自动同步。请在设置中允许访问照片和视频。';
    }
    
    final shouldOpenSettings = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('需要权限'),
        content: Text(content),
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

  @override
  Widget build(BuildContext context) {
    final syncState = ref.watch(syncStateProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('自动同步')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Sync toggle card
                Card(
                  child: SwitchListTile(
                    title: const Text(
                      '自动同步',
                      style:
                          TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                    ),
                    subtitle: Text('开启后将自动上传到 手机备份-$_deviceName'),
                    value: _enabled,
                    onChanged: (value) async {
                      if (value) {
                        // First check photo/video permissions
                        final hasPermission = await _ensurePermission();
                        if (!hasPermission) {
                          await _showPermissionDialog();
                          return;
                        }
                        // Then check background execution permission (show prompt only once)
                        final bgPromptShown = await BackgroundPermissionService.isPromptAlreadyShown();
                        if (!bgPromptShown) {
                          final goSettings = await BackgroundPermissionService.showBackgroundPermissionDialog(context);
                          if (goSettings) {
                            await BackgroundPermissionService.openBackgroundSettings(context);
                          }
                        }
                      }
                      setState(() => _enabled = value);
                      ref.read(syncStateProvider.notifier).setEnabled(value);
                    },
                    secondary: Icon(
                      Icons.cloud_sync,
                      color: theme.colorScheme.primary,
                      size: 28,
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // Settings card
                Card(
                  child: Column(
                    children: [
                      SwitchListTile(
                        title: const Text('同步视频'),
                        subtitle: const Text('关闭后仅同步照片'),
                        value: _includeVideos,
                        onChanged: (value) {
                          setState(() => _includeVideos = value);
                          ref
                              .read(syncStateProvider.notifier)
                              .setIncludeVideos(value);
                        },
                        secondary: const Icon(Icons.videocam_outlined),
                      ),
                      const Divider(height: 1, indent: 16, endIndent: 16),
                      ListTile(
                        leading: const Icon(Icons.folder_outlined),
                        title: const Text('同步目录'),
                        subtitle: Text('手机备份-$_deviceName'),
                      ),
                      const Divider(height: 1, indent: 16, endIndent: 16),
                      ListTile(
                        leading: const Icon(Icons.photo_library_outlined),
                        title: const Text('照片目录'),
                        subtitle: Text('手机备份-$_deviceName/照片'),
                      ),
                      const Divider(height: 1, indent: 16, endIndent: 16),
                      ListTile(
                        leading: const Icon(Icons.videocam_outlined),
                        title: const Text('视频目录'),
                        subtitle: Text('手机备份-$_deviceName/视频'),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // Sync status card
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '同步状态',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _buildStatusContent(context, syncState),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Manual sync button
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: syncState.status == SyncStatus.uploading ||
                            syncState.status == SyncStatus.scanning
                        ? () =>
                            ref.read(syncStateProvider.notifier).cancelSync()
                        : () async {
                            final hasPermission = await _ensurePermission();
                            if (!hasPermission) {
                              await _showPermissionDialog();
                              return;
                            }
                            // Check background execution permission (show prompt only once)
                            final bgPromptShown = await BackgroundPermissionService.isPromptAlreadyShown();
                            if (!bgPromptShown) {
                              final goSettings = await BackgroundPermissionService.showBackgroundPermissionDialog(context);
                              if (goSettings) {
                                await BackgroundPermissionService.openBackgroundSettings(context);
                              }
                            }
                            ref.read(syncStateProvider.notifier).startSync();
                          },
                    icon: Icon(
                      syncState.status == SyncStatus.uploading ||
                              syncState.status == SyncStatus.scanning
                          ? Icons.stop
                          : Icons.sync,
                    ),
                    label: Text(
                      syncState.status == SyncStatus.uploading ||
                              syncState.status == SyncStatus.scanning
                          ? '取消同步'
                          : '立即同步',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          syncState.status == SyncStatus.uploading ||
                                  syncState.status == SyncStatus.scanning
                              ? Colors.red
                              : theme.colorScheme.primary,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    '同步会将手机相册中的照片和视频上传到云端的对应目录。已同步的文件不会重复上传。',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildStatusContent(BuildContext context, SyncState state) {
    final theme = Theme.of(context);

    switch (state.status) {
      case SyncStatus.idle:
        return Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green[400], size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                state.lastSyncTime != null
                    ? '上次同步: ${_formatTime(state.lastSyncTime!)}'
                    : '尚未同步过',
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ],
        );

      case SyncStatus.scanning:
        return Row(
          children: [
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 12),
            Text('正在扫描相册...', style: theme.textTheme.bodyMedium),
          ],
        );

      case SyncStatus.uploading:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '正在上传 ${state.syncedCount}/${state.totalToSync}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  '${(state.progress * 100).toInt()}%',
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: state.progress,
                minHeight: 8,
                backgroundColor: Colors.grey[200],
              ),
            ),
            if (state.currentFileName != null) ...[
              const SizedBox(height: 8),
              Text(
                '当前: ${state.currentFileName}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        );

      case SyncStatus.paused:
        return Row(
          children: [
            Icon(Icons.pause_circle, color: Colors.orange[400], size: 20),
            const SizedBox(width: 8),
            Text('同步已暂停', style: theme.textTheme.bodyMedium),
          ],
        );

      case SyncStatus.error:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.error, color: Colors.red, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    state.errorMessage ?? '同步出错',
                    style: theme.textTheme.bodyMedium?.copyWith(color: Colors.red),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        );
    }
  }

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final diff = now.difference(time);
    if (diff.inMinutes < 1) return '刚刚';
    if (diff.inMinutes < 60) return '${diff.inMinutes} 分钟前';
    if (diff.inHours < 24) return '${diff.inHours} 小时前';
    return '${time.month}月${time.day}日 ${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }
}
