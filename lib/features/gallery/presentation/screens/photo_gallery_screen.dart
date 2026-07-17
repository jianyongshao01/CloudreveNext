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
import '../../../file_browser/data/datasources/file_remote_datasource.dart';
import '../../../file_browser/presentation/providers/file_browser_provider.dart';
import '../../../../core/api/dio_provider.dart';
import '../../../../core/widgets/top_toast.dart';
import '../widgets/timeline_header.dart';
import '../widgets/photo_grid_item.dart';

class PhotoGalleryScreen extends ConsumerStatefulWidget {
  const PhotoGalleryScreen({super.key});

  @override
  ConsumerState<PhotoGalleryScreen> createState() => _PhotoGalleryScreenState();
}

class _PhotoGalleryScreenState extends ConsumerState<PhotoGalleryScreen> {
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

  void _selectAll(List<GalleryItem> allPhotos) {
    setState(() {
      final allIds = allPhotos.map((f) => f.id).toSet();
      if (_selectedItems.length == allIds.length && allIds.every((id) => _selectedItems.contains(id))) {
        _selectedItems.clear();
      } else {
        _selectedItems.clear();
        _selectedItems.addAll(allIds);
      }
    });
  }

  void _onPhotoTap(GalleryItem item, List<GalleryItem> allItems, int index) {
    if (_isSelecting) {
      _toggleItemSelection(item);
    } else {
      context.push('/photo-viewer', extra: {
        'items': allItems,
        'initialIndex': index,
      });
    }
  }

  void _onPhotoLongPress(GalleryItem item) {
    if (!_isSelecting) {
      setState(() {
        _isSelecting = true;
        _selectedItems.add(item.id);
      });
    }
  }

  Future<void> _deleteSelected(List<GalleryItem> allPhotos) async {
    if (_selectedItems.isEmpty) return;

    final selectedPhotos = allPhotos.where((p) => _selectedItems.contains(p.id)).toList();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('确认删除'),
        content: Text('确定要删除选中的 ${selectedPhotos.length} 张照片吗？'),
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
      final uris = selectedPhotos.map((p) => p.path).toList();
      await ref.read(fileRepositoryProvider).deleteObjects(items: uris);

      if (!mounted) return;

      ref.invalidate(photosProvider);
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

  Future<void> _shareSelected(List<GalleryItem> allPhotos) async {
    if (_selectedItems.isEmpty) return;
    final selectedPhotos = allPhotos.where((p) => _selectedItems.contains(p.id)).toList();
    if (selectedPhotos.isEmpty) return;

    // Share the first selected photo
    final photo = selectedPhotos.first;
    await ShareHelper.createShareAndShow(context, ref, uri: photo.path, fileName: photo.name);
  }

  Future<void> _downloadSelected(List<GalleryItem> allPhotos) async {
    if (_selectedItems.isEmpty) return;
    final selectedPhotos = allPhotos.where((p) => _selectedItems.contains(p.id)).toList();
    if (selectedPhotos.isEmpty) return;

    final entries = selectedPhotos.map((p) => MapEntry(p.path, p.name)).toList();
    await DownloadHelper.downloadMultiple(context, ref, uriAndNames: entries);
  }

  @override
  Widget build(BuildContext context) {
    final photosAsync = ref.watch(photosProvider);
    final timelineGroups = ref.watch(photoTimelineProvider);
    final syncedNames = ref.watch(syncedFileNamesProvider);

    // Auto-refresh when sync completes (including when all files already existed)
    ref.listen<SyncState>(syncStateProvider, (prev, next) {
      if (next.status == SyncStatus.idle && prev?.status != null && prev!.status != SyncStatus.idle) {
        ref.invalidate(photosProvider);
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
              title: const Text('照片'),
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
      body: photosAsync.when(
        data: (photos) {
          if (photos.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.photo_library, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text('暂无照片', style: TextStyle(fontSize: 16, color: Colors.grey)),
                ],
              ),
            );
          }

          final isAllSelected = _selectedItems.length == photos.length && photos.isNotEmpty;

          return Column(
            children: [
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(photosProvider);
                  },
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: timelineGroups.length,
                    itemBuilder: (context, index) {
                      final group = timelineGroups[index];
                      return _buildTimelineGroup(context, group, photos, syncedNames);
                    },
                  ),
                ),
              ),
              if (_isSelecting)
                BatchActionBar(
                  selectedCount: _selectedItems.length,
                  isAllSelected: isAllSelected,
                  onSelectAll: () => _selectAll(photos),
                  onDelete: () => _deleteSelected(photos),
                  onDownload: () => _downloadSelected(photos),
                  onShare: () => _shareSelected(photos),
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
                onPressed: () => ref.invalidate(photosProvider),
                child: const Text('重试'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTimelineGroup(
    BuildContext context,
    TimelineGroup group,
    List<GalleryItem> allPhotos,
    Set<String> syncedNames,
  ) {
    return StickyHeader(
      header: TimelineHeader(
        label: group.label,
        itemCount: group.items.length,
      ),
      content: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(2),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 2,
          mainAxisSpacing: 2,
        ),
        itemCount: group.items.length,
        itemBuilder: (context, index) {
          final item = group.items[index];
          final globalIndex = allPhotos.indexOf(item);
          final isSynced = syncedNames.contains(item.name);

          return PhotoGridItem(
            item: item,
            isSelected: _selectedItems.contains(item.id),
            isSelecting: _isSelecting,
            isSynced: isSynced,
            onTap: () => _onPhotoTap(item, allPhotos, globalIndex),
            onLongPress: () => _onPhotoLongPress(item),
          );
        },
      ),
    );
  }
}
