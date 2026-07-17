import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/file_filter.dart';
import '../../domain/entities/file_item.dart';
import '../../domain/entities/view_mode.dart';
import '../../data/datasources/file_remote_datasource.dart';
import '../providers/file_browser_provider.dart';
import '../widgets/batch_action_bar.dart';
import '../widgets/file_grid_tile.dart';
import '../widgets/file_list_tile.dart';
import '../widgets/sync_fab.dart';
import '../../../user_profile/presentation/widgets/sync_status_sheet.dart';
import '../widgets/path_breadcrumb.dart';
import 'file_info_screen.dart';
import '../../../gallery/presentation/screens/photo_viewer_screen.dart';
import '../../../gallery/presentation/screens/video_player_screen.dart';
import '../../../gallery/domain/entities/gallery_item.dart';
import '../../../../core/widgets/top_toast.dart';
import '../../../../core/utils/permission_helper.dart';
import '../../../../core/api/dio_provider.dart';
import '../../../file_transfer/presentation/providers/transfer_provider.dart';
import '../widgets/share_helper.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'dart:io';

class FileListScreen extends ConsumerStatefulWidget {
  final String initialPath;

  const FileListScreen({super.key, required this.initialPath});

  @override
  ConsumerState<FileListScreen> createState() => _FileListScreenState();
}

class _FileListScreenState extends ConsumerState<FileListScreen> {
  late String _currentPath;
  bool _isMultiSelect = false;

  @override
  void initState() {
    super.initState();
    _currentPath = widget.initialPath;
    ref.read(currentPathProvider.notifier).state = _currentPath;
  }

  @override
  void dispose() {
    super.dispose();
  }

  void _navigateToPath(String path) {
    setState(() {
      _currentPath = path;
    });
    ref.read(currentPathProvider.notifier).state = path;
    ref.invalidate(directoryProvider(path));
  }

  void _enterDirectory(FileItem dir) {
    // In v4, file.path is already the full cloudreve:// URI
    _navigateToPath(dir.path);
  }

  String _joinPath(String basePath, String name) {
    if (basePath.endsWith('/')) {
      return '$basePath$name';
    }
    return '$basePath/$name';
  }

  String _getDirectoryTitle(String path) {
    // Handle cloudreve:// URIs
    if (path == 'cloudreve://my/' || path == '/' || path.isEmpty) return '全部文件';
    String displayPath = path;
    if (path.startsWith('cloudreve://my/')) {
      displayPath = path.substring('cloudreve://my'.length);
    }
    final segments = displayPath.split('/').where((s) => s.isNotEmpty).toList();
    if (segments.isEmpty) return '全部文件';
    // Decode URL-encoded characters (e.g. %E6%89%8B → 手)
    return Uri.decodeComponent(segments.last);
  }

  void _toggleMultiSelect() {
    setState(() {
      _isMultiSelect = !_isMultiSelect;
      if (!_isMultiSelect) {
        ref.read(fileSelectionProvider.notifier).state = {};
      }
    });
  }

  void _toggleSelection(String id) {
    final current = Set<String>.from(ref.read(fileSelectionProvider));
    if (current.contains(id)) {
      current.remove(id);
    } else {
      current.add(id);
    }
    ref.read(fileSelectionProvider.notifier).state = current;
  }

  void _openFile(FileItem file, List<FileItem> allFiles) {
    final category = file.fileCategory;
    if (category == 'image') {
      // Convert all image files in the directory to GalleryItems for the viewer
      final imageFiles = allFiles
          .where((f) => !f.isDirectory && f.fileCategory == 'image')
          .toList();
      final galleryItems = imageFiles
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
      final initialIndex = galleryItems.indexWhere((g) => g.id == file.id);
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PhotoViewerScreen(
            items: galleryItems,
            initialIndex: initialIndex >= 0 ? initialIndex : 0,
          ),
        ),
      );
    } else if (category == 'video') {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => VideoPlayerScreen(fileId: file.path),
        ),
      );
    } else {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => FileInfoScreen(file: file),
        ),
      );
    }
  }

  void _selectAll() {
    final files = ref.read(filteredFilesProvider);
    ref.read(fileSelectionProvider.notifier).state =
        files.map((f) => f.id).toSet();
  }

  void _toggleSelectAll() {
    final files = ref.read(filteredFilesProvider);
    final current = ref.read(fileSelectionProvider);
    final allIds = files.map((f) => f.id).toSet();
    if (current.length == allIds.length && allIds.every((id) => current.contains(id))) {
      // All selected → deselect all
      ref.read(fileSelectionProvider.notifier).state = {};
    } else {
      // Select all
      ref.read(fileSelectionProvider.notifier).state = allIds;
    }
  }

  Future<void> _shareSelected() async {
    final selection = ref.read(fileSelectionProvider);
    if (selection.isEmpty) return;

    final files = ref.read(filteredFilesProvider);
    final selectedFiles = files.where((f) => selection.contains(f.id)).toList();
    if (selectedFiles.isEmpty) return;

    // Share the first selected item
    final file = selectedFiles.first;
    await ShareHelper.createShareAndShow(context, ref, uri: file.path, fileName: file.name);
  }

  Future<void> _downloadSelected() async {
    // Request storage permission first
    final hasPermission = await PermissionHelper.requestStoragePermission(context);
    if (!hasPermission) return;

    final selection = ref.read(fileSelectionProvider);
    if (selection.isEmpty) return;

    final files = ref.read(filteredFilesProvider);
    final selectedFiles = files.where((f) => selection.contains(f.id)).where((f) => !f.isDirectory).toList();

    if (selectedFiles.isEmpty) {
      if (mounted) {
        TopToast.show(context, '请选择文件进行下载（不支持文件夹）', type: ToastType.info);
      }
      return;
    }

    try {
      final downloadManager = ref.read(downloadManagerProvider.notifier);
      final tempDir = await getTemporaryDirectory();

      for (final file in selectedFiles) {
        final savePath = p.join(tempDir.path, file.name);
        // Fire and forget - downloads run in background and appear in download manager
        downloadManager.startDownload(file.path, file.name, savePath);
      }

      if (mounted) {
        TopToast.show(context, '已添加 ${selectedFiles.length} 个下载任务', type: ToastType.success);
      }
    } catch (e) {
      if (mounted) {
        TopToast.show(context, '下载失败: $e', type: ToastType.error);
      }
    }
  }

  Future<void> _deleteSelected() async {
    final selection = ref.read(fileSelectionProvider);
    if (selection.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('确认删除'),
        content: Text('确定要删除选中的 ${selection.length} 个项目吗？'),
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

    final files = ref.read(filteredFilesProvider);
    final selectedDirs = files
        .where((f) => f.isDirectory && selection.contains(f.id))
        .map((f) => f.path) // v4: path is already cloudreve:// URI
        .toList();
    final selectedItems = files
        .where((f) => !f.isDirectory && selection.contains(f.id))
        .map((f) => f.path) // v4: use path (URI) instead of id
        .toList();

    try {
      await ref.read(fileRepositoryProvider).deleteObjects(
            dirs: selectedDirs,
            items: selectedItems,
          );
      ref.invalidate(directoryProvider(_currentPath));
      ref.read(fileSelectionProvider.notifier).state = {};
      setState(() => _isMultiSelect = false);
      if (mounted) {
        TopToast.show(context, '删除成功', type: ToastType.success);
      }
    } catch (e) {
      if (mounted) {
        TopToast.show(context, '删除失败: $e', type: ToastType.error);
      }
    }
  }

  Future<void> _createFolder() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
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
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('创建'),
          ),
        ],
      ),
    );

    if (name == null || name.isEmpty) return;

    try {
      await ref.read(fileRepositoryProvider).createDirectory(_currentPath, name);
      ref.invalidate(directoryProvider(_currentPath));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('文件夹创建成功')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('创建失败: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewMode = ref.watch(viewModeProvider);
    final filter = ref.watch(fileFilterProvider);
    final selection = ref.watch(fileSelectionProvider);
    final filteredFiles = ref.watch(filteredFilesProvider);
    final directoryAsync = ref.watch(directoryProvider(_currentPath));

    // Sort: directories first, then by name
    final sortedFiles = List<FileItem>.from(filteredFiles)
      ..sort((a, b) {
        if (a.isDirectory && !b.isDirectory) return -1;
        if (!a.isDirectory && b.isDirectory) return 1;
        return a.name.compareTo(b.name);
      });

    return Scaffold(
      appBar: _isMultiSelect
          ? AppBar(
              leading: IconButton(
                icon: const Icon(Icons.close),
                onPressed: _toggleMultiSelect,
              ),
              title: Text('已选择 ${selection.length} 项'),
              actions: [
                IconButton(
                  icon: const Icon(Icons.select_all),
                  tooltip: '全选',
                  onPressed: _selectAll,
                ),
              ],
            )
          : AppBar(
              title: Text(_getDirectoryTitle(_currentPath)),
              actions: [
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
                IconButton(
                  icon: Icon(
                    viewMode == ViewMode.list
                        ? Icons.grid_view
                        : Icons.view_list,
                  ),
                  tooltip: viewMode == ViewMode.list ? '网格视图' : '列表视图',
                  onPressed: () {
                    ref.read(viewModeProvider.notifier).state =
                        viewMode.toggled;
                  },
                ),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    switch (value) {
                      case 'new_folder':
                        _createFolder();
                        break;
                      case 'select':
                        _toggleMultiSelect();
                        break;
                    }
                  },
                  itemBuilder: (ctx) => [
                    const PopupMenuItem(
                      value: 'new_folder',
                      child: Row(
                        children: [
                          Icon(Icons.create_new_folder),
                          SizedBox(width: 8),
                          Text('新建文件夹'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'select',
                      child: Row(
                        children: [
                          Icon(Icons.checklist),
                          SizedBox(width: 8),
                          Text('多选'),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
      body: Column(
        children: [
          // Breadcrumb navigation
          if (!_isMultiSelect) PathBreadcrumb(path: _currentPath, onPathTap: _navigateToPath),

          // Filter tabs
          if (!_isMultiSelect) _buildFilterTabs(filter),

          // File list
          Expanded(
            child: directoryAsync.when(
              data: (_) => sortedFiles.isEmpty
                  ? _buildEmptyState()
                  : viewMode == ViewMode.list
                      ? _buildListView(sortedFiles, selection)
                      : _buildGridView(sortedFiles, selection),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => _buildErrorState(error),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _isMultiSelect
          ? BatchActionBar(
              selectedCount: selection.length,
              isAllSelected: selection.length == filteredFiles.length && filteredFiles.isNotEmpty,
              onSelectAll: _toggleSelectAll,
              onDelete: _deleteSelected,
              onDownload: _downloadSelected,
              onShare: _shareSelected,
            )
          : null,
      floatingActionButton: _isMultiSelect
          ? null
          : SyncFab(
              currentPath: pathToUri(_currentPath),
              onRefresh: () => ref.invalidate(directoryProvider(_currentPath)),
            ),
    );
  }

  Widget _buildFilterTabs(FileFilterType currentFilter) {
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context).dividerColor,
            width: 0.5,
          ),
        ),
      ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        children: FileFilterType.values.map((filter) {
          final isSelected = filter == currentFilter;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: FilterChip(
              label: Text(filter.label),
              selected: isSelected,
              onSelected: (_) {
                ref.read(fileFilterProvider.notifier).state = filter;
              },
              showCheckmark: false,
              selectedColor: Theme.of(context).colorScheme.primaryContainer,
              backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildListView(List<FileItem> files, Set<String> selection) {
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(directoryProvider(_currentPath));
        await ref.read(directoryProvider(_currentPath).future);
      },
      child: ListView.builder(
        itemCount: files.length,
        itemBuilder: (context, index) {
          final file = files[index];
          return FileListTile(
            file: file,
            isSelected: selection.contains(file.id),
            isMultiSelect: _isMultiSelect,
            onTap: () {
              if (_isMultiSelect) {
                _toggleSelection(file.id);
              } else if (file.isDirectory) {
                _enterDirectory(file);
              } else {
                _openFile(file, files);
              }
            },
            onLongPress: () {
              if (!_isMultiSelect) {
                _toggleMultiSelect();
                _toggleSelection(file.id);
              }
            },
          );
        },
      ),
    );
  }

  Widget _buildGridView(List<FileItem> files, Set<String> selection) {
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(directoryProvider(_currentPath));
        await ref.read(directoryProvider(_currentPath).future);
      },
      child: GridView.builder(
        padding: const EdgeInsets.all(8),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
          childAspectRatio: 0.75,
        ),
        itemCount: files.length,
        itemBuilder: (context, index) {
          final file = files[index];
          return FileGridTile(
            file: file,
            isSelected: selection.contains(file.id),
            isMultiSelect: _isMultiSelect,
            onTap: () {
              if (_isMultiSelect) {
                _toggleSelection(file.id);
              } else if (file.isDirectory) {
                _enterDirectory(file);
              } else {
                _openFile(file, files);
              }
            },
            onLongPress: () {
              if (!_isMultiSelect) {
                _toggleMultiSelect();
                _toggleSelection(file.id);
              }
            },
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.folder_open,
            size: 80,
            color: Colors.grey.shade300,
          ),
          const SizedBox(height: 16),
          Text(
            '此文件夹为空',
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '点击右下角按钮新建文件夹或上传文件',
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey.shade400,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(Object error) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, size: 64, color: Colors.red),
          const SizedBox(height: 16),
          Text('加载失败: $error'),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () => ref.invalidate(directoryProvider(_currentPath)),
            child: const Text('重试'),
          ),
        ],
      ),
    );
  }
}
