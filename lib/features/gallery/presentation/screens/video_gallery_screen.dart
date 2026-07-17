import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sticky_headers/sticky_headers.dart';
import '../../domain/entities/gallery_item.dart';
import '../../domain/entities/timeline_group.dart';
import '../providers/gallery_provider.dart';
import '../../../user_profile/presentation/providers/sync_provider.dart';
import '../../../user_profile/data/sync_service.dart';
import '../../../user_profile/presentation/widgets/sync_status_sheet.dart';
import '../../../file_browser/presentation/widgets/sync_fab.dart';
import '../../../file_browser/presentation/widgets/batch_action_bar.dart';
import '../../../file_browser/presentation/widgets/share_helper.dart';
import '../../../file_browser/presentation/providers/file_browser_provider.dart';
import '../../../../core/widgets/top_toast.dart';
import '../widgets/timeline_header.dart';
import '../widgets/video_grid_item.dart';

class VideoGalleryScreen extends ConsumerStatefulWidget {
  const VideoGalleryScreen({super.key});

  @override
  ConsumerState<VideoGalleryScreen> createState() => _VideoGalleryScreenState();
}

class _VideoGalleryScreenState extends ConsumerState<VideoGalleryScreen> {
  bool _isSelecting = false;
  final Set<String> _selectedItems = {};

  void _toggleSelectionMode() {
    setState(() {
      _isSelecting = !_isSelecting;
      if (!_isSelecting) {
        _selectedItems.clear();
      }
    });
  }

  void _toggleItemSelection(GalleryItem item) {
    setState(() {
      if (_selectedItems.contains(item.id)) {
        _selectedItems.remove(item.id);
      } else {
        _selectedItems.add(item.id);
      }
    });
  }

  void _selectAll(List<GalleryItem> allVideos) {
    setState(() {
      final allIds = allVideos.map((v) => v.id).toSet();
      if (_selectedItems.length == allIds.length && allIds.every((id) => _selectedItems.contains(id))) {
        _selectedItems.clear();
      } else {
        _selectedItems.clear();
        _selectedItems.addAll(allIds);
      }
    });
  }

  void _onVideoTap(GalleryItem item) {
    if (_isSelecting) {
      _toggleItemSelection(item);
    } else {
      context.push('/video-player', extra: {'fileId': item.path});
    }
  }

  void _onVideoLongPress(GalleryItem item) {
    if (!_isSelecting) {
      setState(() {
        _isSelecting = true;
        _selectedItems.add(item.id);
      });
    }
  }

  Future<void> _deleteSelected(List<GalleryItem> allVideos) async {
    if (_selectedItems.isEmpty) return;

    final selectedVideos = allVideos.where((v) => _selectedItems.contains(v.id)).toList();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('确认删除'),
        content: Text('确定要删除选中的 ${selectedVideos.length} 个视频吗？'),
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

    TopToast.show(context, '正在删除...', type: ToastType.loading);

    try {
      final uris = selectedVideos.map((v) => v.path).toList();
      await ref.read(fileRepositoryProvider).deleteObjects(items: uris);

      if (!mounted) return;

      ref.invalidate(videosProvider);
      setState(() {
        _selectedItems.clear();
        _isSelecting = false;
      });
      TopToast.show(context, '删除成功', type: ToastType.success);
    } catch (e) {
      if (mounted) {
        TopToast.show(context, '删除失败: $e', type: ToastType.error);
      }
    }
  }

  Future<void> _shareSelected(List<GalleryItem> allVideos) async {
    if (_selectedItems.isEmpty) return;
    final selectedVideos = allVideos.where((v) => _selectedItems.contains(v.id)).toList();
    if (selectedVideos.isEmpty) return;

    final video = selectedVideos.first;
    await ShareHelper.createShareAndShow(context, ref, uri: video.path, fileName: video.name);
  }

  Future<void> _downloadSelected(List<GalleryItem> allVideos) async {
    if (_selectedItems.isEmpty) return;
    final selectedVideos = allVideos.where((v) => _selectedItems.contains(v.id)).toList();
    if (selectedVideos.isEmpty) return;

    final entries = selectedVideos.map((v) => MapEntry(v.path, v.name)).toList();
    await DownloadHelper.downloadMultiple(context, ref, uriAndNames: entries);
  }

  @override
  Widget build(BuildContext context) {
    final videosAsync = ref.watch(videosProvider);
    final timelineGroups = ref.watch(videoTimelineProvider);
    final syncedNames = ref.watch(syncedFileNamesProvider);

    // Auto-refresh when sync completes (including when all files already existed)
    ref.listen<SyncState>(syncStateProvider, (prev, next) {
      if (next.status == SyncStatus.idle && prev?.status != null && prev!.status != SyncStatus.idle) {
        ref.invalidate(videosProvider);
        ref.invalidate(syncedFileNamesProvider);
      }
    });

    return Scaffold(
      appBar: _isSelecting
          ? AppBar(
              leading: IconButton(
                icon: const Icon(Icons.close),
                onPressed: _toggleSelectionMode,
              ),
              title: Text('${_selectedItems.length} 项已选择'),
            )
          : AppBar(
              title: const Text('视频'),
              actions: [
                IconButton(
                  icon: const Icon(Icons.search),
                  onPressed: () {},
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
      floatingActionButton: _isSelecting
          ? null
          : const SyncFab(currentPath: 'cloudreve://my/'),
      body: videosAsync.when(
        data: (videos) {
          if (videos.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.videocam, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text('暂无视频', style: TextStyle(fontSize: 16, color: Colors.grey)),
                ],
              ),
            );
          }

          final isAllSelected = _selectedItems.length == videos.length && videos.isNotEmpty;

          return Column(
            children: [
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(videosProvider);
                  },
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: timelineGroups.length,
                    itemBuilder: (context, index) {
                      final group = timelineGroups[index];
                      return _buildTimelineGroup(context, group, videos, syncedNames);
                    },
                  ),
                ),
              ),
              if (_isSelecting)
                BatchActionBar(
                  selectedCount: _selectedItems.length,
                  isAllSelected: isAllSelected,
                  onSelectAll: () => _selectAll(videos),
                  onDelete: () => _deleteSelected(videos),
                  onDownload: () => _downloadSelected(videos),
                  onShare: () => _shareSelected(videos),
                ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              Text('加载失败: $error'),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => ref.invalidate(videosProvider),
                child: const Text('重试'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTimelineGroup(BuildContext context, TimelineGroup group, List<GalleryItem> allVideos, Set<String> syncedNames) {
    return StickyHeader(
      header: TimelineHeader(
        label: group.label,
        itemCount: group.items.length,
      ),
      content: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(8),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
        ),
        itemCount: group.items.length,
        itemBuilder: (context, index) {
          final item = group.items[index];
          final isSynced = syncedNames.contains(item.name);

          return VideoGridItem(
            item: item,
            isSelected: _selectedItems.contains(item.id),
            isSelecting: _isSelecting,
            isSynced: isSynced,
            onTap: () => _onVideoTap(item),
            onLongPress: () => _onVideoLongPress(item),
          );
        },
      ),
    );
  }
}
