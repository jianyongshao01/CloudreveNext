import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/sync_provider.dart';
import '../../data/sync_service.dart';

class SyncStatusSheet extends ConsumerWidget {
  const SyncStatusSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final syncState = ref.watch(syncStateProvider);
    final theme = Theme.of(context);

    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.3,
      maxChildSize: 0.85,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          ),
          child: Column(
            children: [
              // Handle bar
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 8),
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              // Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    Text(
                      '同步状态',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    if (syncState.status == SyncStatus.uploading ||
                        syncState.status == SyncStatus.scanning)
                      TextButton.icon(
                        onPressed: () =>
                            ref.read(syncStateProvider.notifier).cancelSync(),
                        icon: const Icon(Icons.stop, size: 18),
                        label: const Text('取消'),
                      )
                    else
                      TextButton.icon(
                        onPressed: () =>
                            ref.read(syncStateProvider.notifier).startSync(),
                        icon: const Icon(Icons.sync, size: 18),
                        label: const Text('立即同步'),
                      ),
                  ],
                ),
              ),

              // Progress summary
              if (syncState.status == SyncStatus.uploading)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '已同步 ${syncState.syncedCount}/${syncState.totalToSync}',
                            style: theme.textTheme.bodyMedium,
                          ),
                          Text(
                            '${(syncState.progress * 100).toInt()}%',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: syncState.progress,
                          minHeight: 6,
                          backgroundColor: Colors.grey[200],
                        ),
                      ),
                    ],
                  ),
                ),

              // Status summary for idle/error
              if (syncState.status == SyncStatus.idle && syncState.files.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: [
                      Icon(Icons.check_circle, color: Colors.green[400], size: 18),
                      const SizedBox(width: 8),
                      Text(
                        '同步完成: ${syncState.syncedCount}/${syncState.totalToSync} 个文件',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),

              if (syncState.status == SyncStatus.scanning)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: [
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 12),
                      Text('正在扫描相册...', style: theme.textTheme.bodyMedium),
                    ],
                  ),
                ),

              if (syncState.status == SyncStatus.error)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: [
                      const Icon(Icons.error, color: Colors.red, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          syncState.errorMessage ?? '同步出错',
                          style: theme.textTheme.bodyMedium?.copyWith(color: Colors.red),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),

              const Divider(height: 24),

              // File list
              Expanded(
                child: syncState.files.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.cloud_sync_outlined,
                                size: 48, color: Colors.grey[400]),
                            const SizedBox(height: 12),
                            Text(
                              '点击"立即同步"开始备份相册',
                              style: TextStyle(color: Colors.grey[500]),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        controller: scrollController,
                        itemCount: syncState.files.length,
                        itemBuilder: (context, index) {
                          final file = syncState.files[index];
                          return _buildFileItem(context, file, theme);
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFileItem(BuildContext context, SyncFileItem file, ThemeData theme) {
    IconData icon;
    Color iconColor;
    Widget? trailing;

    switch (file.status) {
      case SyncFileStatus.pending:
        icon = Icons.schedule;
        iconColor = Colors.grey;
        break;
      case SyncFileStatus.uploading:
        icon = Icons.cloud_upload;
        iconColor = Colors.blue;
        trailing = const SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2),
        );
        break;
      case SyncFileStatus.completed:
        icon = Icons.check_circle;
        iconColor = Colors.green;
        break;
      case SyncFileStatus.failed:
        icon = Icons.error_outline;
        iconColor = Colors.red;
        trailing = Tooltip(
          message: file.error ?? '失败',
          child: const Icon(Icons.info_outline, size: 16, color: Colors.red),
        );
        break;
    }

    return ListTile(
      leading: Icon(icon, color: iconColor, size: 20),
      title: Text(
        file.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: file.status == SyncFileStatus.failed ? Colors.red : null,
        ),
      ),
      subtitle: file.status == SyncFileStatus.failed
          ? Text(file.error ?? '上传失败',
              style: const TextStyle(color: Colors.red, fontSize: 12))
          : null,
      trailing: trailing,
      dense: true,
      visualDensity: VisualDensity.compact,
    );
  }
}
