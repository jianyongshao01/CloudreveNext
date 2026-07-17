import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/file_item.dart';
import '../../domain/repositories/file_repository.dart';
import '../providers/file_browser_provider.dart';
import '../../../../core/widgets/top_toast.dart';

class FileInfoScreen extends ConsumerWidget {
  final FileItem file;

  const FileInfoScreen({super.key, required this.file});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('文件详情'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _buildFileHeader(context),
            const SizedBox(height: 24),
            _buildMetadataCard(context),
            const SizedBox(height: 24),
            _buildActionButtons(context, ref),
          ],
        ),
      ),
    );
  }

  Widget _buildFileHeader(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            color: _getFileColor().withOpacity(0.1),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(
            _getFileIcon(),
            size: 48,
            color: _getFileColor(),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          file.name,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
          textAlign: TextAlign.center,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 4),
        Text(
          file.formattedSize,
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey.shade600,
          ),
        ),
      ],
    );
  }

  Widget _buildMetadataCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '文件信息',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const Divider(),
            _buildInfoRow('类型', file.isDirectory ? '文件夹' : file.extension.toUpperCase()),
            _buildInfoRow('大小', file.formattedSize),
            _buildInfoRow('路径', _displayPath(file.path)),
            _buildInfoRow('修改时间', _formatDate(file.updatedAt)),
            _buildInfoRow('创建时间', _formatDate(file.createdAt)),
            if (file.imageWidth != null && file.imageHeight != null)
              _buildInfoRow('尺寸', '${file.imageWidth} x ${file.imageHeight}'),
            _buildInfoRow('来源', file.sourceEnabled ? '已启用' : '未启用'),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 14,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context, WidgetRef ref) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '操作',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const Divider(),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                if (!file.isDirectory)
                  _buildActionButton(
                    context,
                    icon: Icons.preview,
                    label: '预览',
                    color: Colors.blue,
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('预览功能开发中')),
                      );
                    },
                  ),
                if (!file.isDirectory)
                  _buildActionButton(
                    context,
                    icon: Icons.download,
                    label: '下载',
                    color: Colors.green,
                    onTap: () => _downloadFile(context, ref),
                  ),
                _buildActionButton(
                  context,
                  icon: Icons.share,
                  label: '分享',
                  color: Colors.orange,
                  onTap: () => _shareFile(context, ref),
                ),
                _buildActionButton(
                  context,
                  icon: Icons.edit,
                  label: '重命名',
                  color: Colors.purple,
                  onTap: () => _renameFile(context, ref),
                ),
                _buildActionButton(
                  context,
                  icon: Icons.delete,
                  label: '删除',
                  color: Colors.red,
                  onTap: () => _deleteFile(context, ref),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton(
    BuildContext context, {
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(color: color, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _downloadFile(BuildContext context, WidgetRef ref) async {
    try {
      final url = await ref.read(fileRepositoryProvider).getDownloadUrl(file.path);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('下载链接: $url')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('获取下载链接失败: $e')),
        );
      }
    }
  }

  Future<void> _shareFile(BuildContext context, WidgetRef ref) async {
    try {
      final shareLink = await ref.read(fileRepositoryProvider).createShare(
            ShareRequest(
              id: file.id,
              isDir: file.isDirectory,
              expire: 86400,
              downloads: 0,
              preview: true,
            ),
          );
      if (context.mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('分享链接'),
            content: SelectableText(shareLink.url),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('关闭'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('分享失败: $e')),
        );
      }
    }
  }

  Future<void> _renameFile(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController(text: file.name);
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('重命名'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('确定'),
          ),
        ],
      ),
    );

    if (newName == null || newName.isEmpty || newName == file.name) return;

    try {
      await ref.read(fileRepositoryProvider).renameObject(file.path, newName);
      // Invalidate parent directory so the file list refreshes on return
      ref.invalidate(directoryProvider(_getParentPath(file.path)));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('重命名成功')),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('重命名失败: $e')),
        );
      }
    }
  }

  Future<void> _deleteFile(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('确认删除'),
        content: Text('确定要删除 "${file.name}" 吗？此操作不可恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('删除'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      if (file.isDirectory) {
        await ref.read(fileRepositoryProvider).deleteObjects(
              dirs: [file.path],
            );
      } else {
        await ref.read(fileRepositoryProvider).deleteObjects(
              items: [file.path],
            );
      }
      // Invalidate parent directory so the file list refreshes on return
      ref.invalidate(directoryProvider(_getParentPath(file.path)));
      if (context.mounted) {
        TopToast.show(context, '删除成功', type: ToastType.success);
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (context.mounted) {
        TopToast.show(context, '删除失败: $e', type: ToastType.error);
      }
    }
  }

  IconData _getFileIcon() {
    if (file.isDirectory) return Icons.folder;
    switch (file.fileCategory) {
      case 'image':
        return Icons.image;
      case 'video':
        return Icons.video_library;
      case 'audio':
        return Icons.audiotrack;
      case 'document':
        return Icons.description;
      case 'archive':
        return Icons.archive;
      default:
        return Icons.insert_drive_file;
    }
  }

  Color _getFileColor() {
    if (file.isDirectory) return Colors.amber;
    switch (file.fileCategory) {
      case 'image':
        return Colors.green;
      case 'video':
        return Colors.orange;
      case 'audio':
        return Colors.purple;
      case 'document':
        return Colors.blue;
      case 'archive':
        return Colors.brown;
      default:
        return Colors.grey;
    }
  }

  String _getParentPath(String path) {
    // Remove trailing slash if present
    final p = path.endsWith('/') ? path.substring(0, path.length - 1) : path;
    final lastSlash = p.lastIndexOf('/');
    if (lastSlash <= 0) return p;
    return p.substring(0, lastSlash);
  }

  String _displayPath(String path) {
    if (path.startsWith('cloudreve://my/')) {
      return path.substring('cloudreve://my'.length);
    }
    if (path.startsWith('cloudreve://my')) {
      return '/';
    }
    return path;
  }

  String _formatDate(String dateStr) {
    if (dateStr.isEmpty) return '--';
    try {
      final date = DateTime.parse(dateStr);
      return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} '
          '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}:${date.second.toString().padLeft(2, '0')}';
    } catch (_) {
      return dateStr;
    }
  }
}
