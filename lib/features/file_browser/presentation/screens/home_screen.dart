import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../domain/entities/file_filter.dart';
import '../../domain/entities/file_item.dart';
import '../../../gallery/domain/entities/gallery_item.dart';
import '../providers/file_browser_provider.dart';
import '../widgets/category_card.dart';
import '../widgets/sync_fab.dart';
import '../../../user_profile/presentation/widgets/sync_status_sheet.dart';
import 'file_info_screen.dart';
import 'file_list_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  Widget build(BuildContext context) {
    final directoryAsync = ref.watch(directoryProvider('/'));

    return Scaffold(
      appBar: AppBar(
        title: const Text('CloudreveNext'),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: '搜索',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const FileListScreen(initialPath: '/'),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.cloud_sync),
            tooltip: '同步状态',
            onPressed: () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => const SyncStatusSheet(),
              );
            },
          ),
        ],
      ),
      floatingActionButton: const SyncFab(currentPath: 'cloudreve://my/'),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(directoryProvider('/'));
          await ref.read(directoryProvider('/').future);
        },
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            _buildCategoryCards(context),
            const SizedBox(height: 16),
            _buildRecentFilesHeader(context),
            const SizedBox(height: 8),
            _buildRecentFiles(context, directoryAsync),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryCards(BuildContext context) {
    return SizedBox(
      height: 100,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          CategoryCard(
            label: '文档',
            icon: Icons.description,
            color: Colors.blue,
            onTap: () {
              context.push('/home/files/category?type=document');
            },
          ),
          const SizedBox(width: 12),
          CategoryCard(
            label: '图片',
            icon: Icons.image,
            color: Colors.green,
            onTap: () {
              context.push('/home/files/category?type=image');
            },
          ),
          const SizedBox(width: 12),
          CategoryCard(
            label: '视频',
            icon: Icons.video_library,
            color: Colors.orange,
            onTap: () {
              context.push('/home/files/category?type=video');
            },
          ),
          const SizedBox(width: 12),
          CategoryCard(
            label: '音频',
            icon: Icons.audiotrack,
            color: Colors.purple,
            onTap: () {
              context.push('/home/files/category?type=audio');
            },
          ),
        ],
      ),
    );
  }

  Widget _buildRecentFilesHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text(
            '最近文件',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const FileListScreen(initialPath: '/'),
                ),
              );
            },
            child: const Text('查看全部 >'),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentFiles(
    BuildContext context,
    AsyncValue directoryAsync,
  ) {
    return directoryAsync.when(
      data: (directory) {
        final files = List<FileItem>.from(directory.objects)
          ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
        final recentFiles = files.take(10).toList();

        if (recentFiles.isEmpty) {
          return const SizedBox(
            height: 200,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.folder_open, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text('暂无文件', style: TextStyle(color: Colors.grey)),
                ],
              ),
            ),
          );
        }

        return Column(
          children: recentFiles.map((file) {
            return ListTile(
              leading: _buildFileIcon(file),
              title: Text(
                file.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                _formatRelativeTime(file.updatedAt),
                style: const TextStyle(fontSize: 12),
              ),
              trailing: file.isDirectory
                  ? const Icon(Icons.chevron_right)
                  : Text(
                      file.formattedSize,
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
              onTap: () {
                if (file.isDirectory) {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => FileListScreen(
                        initialPath: file.path,
                      ),
                    ),
                  );
                } else if (file.fileCategory == 'image') {
                  final galleryItems = recentFiles
                      .where((f) => f.fileCategory == 'image')
                      .map((f) => GalleryItem(
                            id: f.id,
                            name: f.name,
                            path: f.path,
                            size: f.size,
                            type: 'image',
                            date: f.updatedAt,
                            createDate: f.createdAt,
                            sourceEnabled: f.sourceEnabled,
                          ))
                      .toList();
                  final idx = galleryItems.indexWhere((g) => g.id == file.id);
                  context.push('/photo-viewer', extra: {
                    'items': galleryItems,
                    'initialIndex': idx >= 0 ? idx : 0,
                  });
                } else if (file.fileCategory == 'video') {
                  context.push('/video-player', extra: {'fileId': file.path});
                } else {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => FileInfoScreen(file: file),
                    ),
                  );
                }
              },
            );
          }).toList(),
        );
      },
      loading: () => const SizedBox(
        height: 200,
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (error, stack) => SizedBox(
        height: 200,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.red),
              const SizedBox(height: 8),
              Text('加载失败: $error'),
              TextButton(
                onPressed: () => ref.invalidate(directoryProvider('/')),
                child: const Text('重试'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showUploadSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text(
                '上传',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.insert_drive_file),
              title: const Text('上传文件'),
              onTap: () {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('文件上传功能开发中...'),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.create_new_folder),
              title: const Text('新建文件夹'),
              onTap: () {
                Navigator.pop(ctx);
                _showCreateFolderDialog(context);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _showCreateFolderDialog(BuildContext context) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('新建文件夹'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: '文件夹名称',
            hintText: '请输入文件夹名称',
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () async {
              final name = controller.text.trim();
              if (name.isEmpty) return;
              Navigator.pop(ctx);
              try {
                final datasource = ref.read(fileRemoteDatasourceProvider);
                await datasource.createDirectory('/', name);
                ref.invalidate(directoryProvider('/'));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('文件夹 "$name" 创建成功'),
                      backgroundColor: Colors.green,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('创建失败: $e'),
                      backgroundColor: Colors.red,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              }
            },
            child: const Text('创建'),
          ),
        ],
      ),
    );
  }

  Widget _buildFileIcon(FileItem file) {
    if (file.isDirectory) {
      return Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Colors.amber.shade100,
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Icon(Icons.folder, color: Colors.amber),
      );
    }

    IconData iconData;
    Color color;
    switch (file.fileCategory) {
      case 'image':
        iconData = Icons.image;
        color = Colors.green;
        break;
      case 'video':
        iconData = Icons.video_library;
        color = Colors.orange;
        break;
      case 'audio':
        iconData = Icons.audiotrack;
        color = Colors.purple;
        break;
      case 'document':
        iconData = Icons.description;
        color = Colors.blue;
        break;
      case 'archive':
        iconData = Icons.archive;
        color = Colors.brown;
        break;
      default:
        iconData = Icons.insert_drive_file;
        color = Colors.grey;
    }

    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(iconData, color: color),
    );
  }

  String _joinPath(String basePath, String name) {
    if (basePath.endsWith('/')) {
      return '$basePath$name';
    }
    return '$basePath/$name';
  }

  String _formatRelativeTime(String dateStr) {
    if (dateStr.isEmpty) return '';
    try {
      final date = DateTime.parse(dateStr);
      final now = DateTime.now();
      final diff = now.difference(date);

      if (diff.inSeconds < 60) return '刚刚';
      if (diff.inMinutes < 60) return '${diff.inMinutes}分钟前';
      if (diff.inHours < 24) return '${diff.inHours}小时前';
      if (diff.inDays < 7) return '${diff.inDays}天前';
      if (diff.inDays < 30) return '${(diff.inDays / 7).floor()}周前';
      if (diff.inDays < 365) return '${(diff.inDays / 30).floor()}个月前';
      return '${(diff.inDays / 365).floor()}年前';
    } catch (_) {
      return dateStr;
    }
  }
}
