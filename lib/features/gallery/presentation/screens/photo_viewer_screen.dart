import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:photo_view/photo_view.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:gal/gal.dart';
import 'package:path/path.dart' as p;
import '../../../../core/api/dio_provider.dart';
import '../../domain/entities/gallery_item.dart';
import '../../data/repositories/gallery_repository_impl.dart';
import '../providers/gallery_provider.dart';
import '../../../file_browser/data/repositories/file_repository_impl.dart';
import '../../../file_browser/presentation/providers/file_browser_provider.dart';
import '../../../../core/widgets/top_toast.dart';
import '../../../../core/utils/permission_helper.dart';
import '../../../file_browser/presentation/widgets/share_helper.dart';
import '../../../file_transfer/presentation/providers/transfer_provider.dart';
import '../../../user_profile/presentation/providers/sync_provider.dart';

class PhotoViewerScreen extends ConsumerStatefulWidget {
  final List<GalleryItem> items;
  final int initialIndex;

  const PhotoViewerScreen({
    super.key,
    required this.items,
    this.initialIndex = 0,
  });

  @override
  ConsumerState<PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends ConsumerState<PhotoViewerScreen> {
  late PageController _pageController;
  late int _currentIndex;
  bool _showOverlay = true;
  double _dragOffset = 0.0;
  bool _isDragging = false;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersive);
  }

  @override
  void dispose() {
    _pageController.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _toggleOverlay() {
    setState(() {
      _showOverlay = !_showOverlay;
    });
  }

  void _onPageChanged(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  String _formatDateTime(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} '
          '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return dateString;
    }
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  @override
  Widget build(BuildContext context) {
    final currentItem = widget.items[_currentIndex];
    final syncedNames = ref.watch(syncedFileNamesProvider);
    final isSynced = syncedNames.contains(currentItem.name);

    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onVerticalDragUpdate: (details) {
          setState(() {
            _isDragging = true;
            _dragOffset += details.delta.dy;
          });
        },
        onVerticalDragEnd: (details) {
          if (_dragOffset.abs() > 100) {
            Navigator.of(context).pop();
          } else {
            setState(() {
              _isDragging = false;
              _dragOffset = 0.0;
            });
          }
        },
        child: Stack(
          children: [
            // Photo gallery
            Transform.translate(
              offset: Offset(0, _isDragging ? _dragOffset : 0),
              child: Transform.scale(
                scale: _isDragging
                    ? 1.0 - (_dragOffset.abs() / 1000).clamp(0.0, 0.3)
                    : 1.0,
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: widget.items.length,
                  onPageChanged: _onPageChanged,
                  itemBuilder: (context, index) {
                    final item = widget.items[index];
                    return _RemoteImagePage(
                      key: ValueKey(item.path),
                      item: item,
                    );
                  },
                ),
              ),
            ),

            // Top overlay with app bar
            if (_showOverlay)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withOpacity(0.7),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: AppBar(
                      backgroundColor: Colors.transparent,
                      elevation: 0,
                      leading: IconButton(
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      title: Text(
                        '${_currentIndex + 1} / ${widget.items.length}',
                        style: const TextStyle(color: Colors.white),
                      ),
                      actions: [
                        if (isSynced)
                          Padding(
                            padding: const EdgeInsets.only(right: 4),
                            child: Icon(
                              Icons.cloud_done,
                              color: Colors.greenAccent,
                              size: 24,
                            ),
                          ),
                        IconButton(
                          icon: const Icon(Icons.info_outline, color: Colors.white),
                          onPressed: () => _showInfoDialog(context, currentItem),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // Bottom overlay with actions
            if (_showOverlay)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Colors.black.withOpacity(0.7),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Page indicator dots
                        if (widget.items.length <= 10)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(
                                widget.items.length,
                                (index) => AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  margin: const EdgeInsets.symmetric(horizontal: 3),
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: index == _currentIndex
                                        ? Colors.white
                                        : Colors.white.withOpacity(0.4),
                                  ),
                                ),
                              ),
                            ),
                          ),

                        // Action buttons
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              _buildActionButton(
                                icon: Icons.download,
                                label: '下载',
                                onPressed: () => _handleDownload(currentItem),
                              ),
                              _buildActionButton(
                                icon: Icons.share,
                                label: '分享',
                                onPressed: () => _handleShare(currentItem),
                              ),
                              _buildActionButton(
                                icon: Icons.delete_outline,
                                label: '删除',
                                onPressed: () => _handleDelete(currentItem),
                              ),
                              _buildActionButton(
                                icon: Icons.info_outline,
                                label: '信息',
                                onPressed: () => _showInfoDialog(context, currentItem),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // Tap area to toggle overlay
            if (!_showOverlay)
              Positioned.fill(
                child: GestureDetector(
                  onTap: _toggleOverlay,
                  child: Container(color: Colors.transparent),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // Image loading is handled by _AsyncImageProvider class below

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: Icon(icon, color: Colors.white, size: 28),
          onPressed: onPressed,
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(color: Colors.white, fontSize: 12),
        ),
      ],
    );
  }

  void _handleDownload(GalleryItem item) async {
    // Request permission first
    final hasPermission = await PermissionHelper.requestSaveToGalleryPermission(context);
    if (!hasPermission) return;

    final scaffold = ScaffoldMessenger.of(context);
    scaffold.showSnackBar(
      const SnackBar(content: Text('正在下载...'), duration: Duration(seconds: 1)),
    );

    try {
      final tempDir = await getTemporaryDirectory();
      final savePath = p.join(tempDir.path, item.name);

      // Use download manager for tracking
      final downloadManager = ref.read(downloadManagerProvider.notifier);
      await downloadManager.startDownload(item.path, item.name, savePath);

      // Save to photo gallery
      final file = File(savePath);
      if (item.isImage) {
        await Gal.putImage(file.path);
      } else if (item.isVideo) {
        await Gal.putVideo(file.path);
      } else {
        await Gal.putImage(file.path); // fallback
      }

      // Clean up temp file
      try { await file.delete(); } catch (_) {}

      if (mounted) {
        scaffold.showSnackBar(
          SnackBar(
            content: Text('"${item.name}" 已保存到相册'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        scaffold.showSnackBar(
          SnackBar(
            content: Text('下载失败: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _handleShare(GalleryItem item) {
    ShareHelper.createShareAndShow(context, ref, uri: item.path, fileName: item.name);
  }

  void _handleDelete(GalleryItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('确认删除'),
        content: Text('确定要删除 "${item.name}" 吗？此操作不可恢复。'),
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
      final fileRepo = ref.read(fileRepositoryProvider);
      await fileRepo.deleteObjects(items: [item.path]);

      if (!mounted) return;

      // Invalidate gallery providers so the gallery screen refreshes on return
      ref.invalidate(photosProvider);
      ref.invalidate(videosProvider);

      // Remove from list
      setState(() {
        final removedIndex = widget.items.indexOf(item);
        widget.items.remove(item);

        // If this was the current page, adjust index
        if (widget.items.isEmpty) {
          // No more items, go back
          TopToast.show(context, '删除成功', type: ToastType.success);
          Navigator.of(context).pop();
          return;
        }

        if (_currentIndex >= widget.items.length) {
          _currentIndex = widget.items.length - 1;
        }
        // Rebuild page controller at new index
        _pageController.dispose();
        _pageController = PageController(initialPage: _currentIndex);
      });

      if (widget.items.isNotEmpty) {
        TopToast.show(context, '"${item.name}" 已删除', type: ToastType.success);
      }
    } catch (e) {
      if (mounted) {
        TopToast.show(context, '删除失败: $e', type: ToastType.error);
      }
    }
  }

  void _showInfoDialog(BuildContext context, GalleryItem item) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('文件信息'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildInfoRow('文件名', item.name),
            _buildInfoRow('大小', _formatSize(item.size)),
            _buildInfoRow('日期', _formatDateTime(item.date)),
            _buildInfoRow('路径', item.path),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 60,
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.grey,
              ),
            ),
          ),
          Expanded(
            child: Text(value),
          ),
        ],
      ),
    );
  }
}

/// Widget that shows thumbnail for instant preview,
/// with a "查看原图" button to manually load the full image.
class _RemoteImagePage extends ConsumerStatefulWidget {
  final GalleryItem item;

  const _RemoteImagePage({super.key, required this.item});

  @override
  ConsumerState<_RemoteImagePage> createState() => _RemoteImagePageState();
}

class _RemoteImagePageState extends ConsumerState<_RemoteImagePage> {
  String? _thumbUrl;
  String? _fullUrl;
  bool _thumbFailed = false;
  bool _fullFailed = false;
  bool _loadingFull = false;

  @override
  void initState() {
    super.initState();
    _loadThumbnail();
  }

  Future<void> _loadThumbnail() async {
    try {
      final repository = ref.read(galleryRepositoryProvider);
      final url = await repository.getThumbnailUrl(widget.item.path);
      if (mounted) {
        setState(() => _thumbUrl = url);
      }
    } catch (e) {
      print('[PHOTO] Error loading thumbnail for ${widget.item.name}: $e');
      if (mounted) {
        setState(() => _thumbFailed = true);
      }
    }
  }

  Future<void> _loadFullImage() async {
    setState(() {
      _loadingFull = true;
      _fullFailed = false;
    });
    try {
      final repository = ref.read(galleryRepositoryProvider);
      final url = await repository.getDownloadUrl(widget.item.path);
      if (!mounted) return;
      await precacheImage(CachedNetworkImageProvider(url), context);
      if (mounted) {
        setState(() {
          _fullUrl = url;
          _loadingFull = false;
        });
      }
    } catch (e) {
      print('[PHOTO] Error loading full image for ${widget.item.name}: $e');
      if (mounted) {
        setState(() {
          _fullFailed = true;
          _loadingFull = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Show full image once loaded
    if (_fullUrl != null) {
      return PhotoView(
        imageProvider: CachedNetworkImageProvider(_fullUrl!),
        minScale: PhotoViewComputedScale.contained,
        maxScale: PhotoViewComputedScale.covered * 3,
        backgroundDecoration: const BoxDecoration(color: Colors.black),
      );
    }

    // Show thumbnail
    if (_thumbUrl != null) {
      return Stack(
        fit: StackFit.expand,
        children: [
          PhotoView(
            imageProvider: CachedNetworkImageProvider(_thumbUrl!),
            minScale: PhotoViewComputedScale.contained,
            maxScale: PhotoViewComputedScale.contained,
            backgroundDecoration: const BoxDecoration(color: Colors.black),
          ),
          // "查看原图" button or loading indicator - positioned at top to avoid bottom action bar
          Positioned(
            top: 100,
            left: 0,
            right: 0,
            child: Center(
              child: _loadingFull
                  ? Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white70,
                            ),
                          ),
                          SizedBox(width: 8),
                          Text(
                            '加载原图中...',
                            style: TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                        ],
                      ),
                    )
                  : _fullFailed
                      ? GestureDetector(
                          onTap: _loadFullImage,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.error_outline, color: Colors.white70, size: 14),
                                SizedBox(width: 6),
                                Text(
                                  '加载失败，点击重试',
                                  style: TextStyle(color: Colors.white70, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        )
                      : GestureDetector(
                          onTap: _loadFullImage,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: Colors.white30),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.hd_outlined, color: Colors.white, size: 16),
                                SizedBox(width: 6),
                                Text(
                                  '查看原图',
                                  style: TextStyle(color: Colors.white, fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                        ),
            ),
          ),
        ],
      );
    }

    // Thumbnail loading failed
    if (_thumbFailed) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.broken_image, color: Colors.white54, size: 64),
            const SizedBox(height: 16),
            const Text(
              '加载失败',
              style: TextStyle(color: Colors.white54),
            ),
            TextButton(
              onPressed: () {
                setState(() => _thumbFailed = false);
                _loadThumbnail();
              },
              child: const Text('重试', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
    }

    // Initial loading state
    return const Center(
      child: CircularProgressIndicator(color: Colors.white),
    );
  }
}
