import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/gallery_item.dart';
import '../providers/gallery_provider.dart';

class VideoGridItem extends StatelessWidget {
  final GalleryItem item;
  final bool isSelected;
  final bool isSelecting;
  final bool isSynced;
  final bool isUploading;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const VideoGridItem({
    super.key,
    required this.item,
    this.isSelected = false,
    this.isSelecting = false,
    this.isSynced = false,
    this.isUploading = false,
    required this.onTap,
    required this.onLongPress,
  });

  String _extractDuration(String fileName) {
    final regex = RegExp(r'(\d{1,2}:\d{2}(:\d{2})?)');
    final match = regex.firstMatch(fileName);
    return match?.group(1) ?? '--:--';
  }

  @override
  Widget build(BuildContext context) {
    final duration = _extractDuration(item.name);

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Video thumbnail
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Consumer(
              builder: (context, ref, child) {
                final thumbnailUrlAsync = ref.watch(thumbnailUrlProvider(item.path));

                return Stack(
                  fit: StackFit.expand,
                  children: [
                    // Thumbnail
                    thumbnailUrlAsync.when(
                      data: (url) => CachedNetworkImage(
                        imageUrl: url,
                        fit: BoxFit.cover,
                        placeholder: (context, url) => Container(
                          color: Colors.grey[200],
                          child: const Center(
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                        errorWidget: (context, url, error) => Container(
                          color: Colors.grey[200],
                          child: const Icon(Icons.videocam, color: Colors.grey),
                        ),
                        fadeInDuration: const Duration(milliseconds: 300),
                      ),
                      loading: () => Container(
                        color: Colors.grey[200],
                        child: const Center(
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                      error: (error, stack) => Container(
                        color: Colors.grey[200],
                        child: const Icon(Icons.videocam, color: Colors.grey),
                      ),
                    ),

                    // Play icon overlay
                    Center(
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.5),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.play_arrow,
                          color: Colors.white,
                          size: 32,
                        ),
                      ),
                    ),

                    // Duration badge
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.7),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          duration,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),

                    // Sync status badge (top-left)
                    if (isSynced || isUploading)
                      Positioned(
                        left: 8,
                        top: 8,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.5),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Icon(
                            isUploading ? Icons.cloud_upload : Icons.cloud_done,
                            size: 14,
                            color: isUploading ? Colors.orange[300] : Colors.white,
                          ),
                        ),
                      ),

                    // Selection overlay
                    if (isSelecting)
                      Container(
                        decoration: BoxDecoration(
                          color: isSelected
                              ? Colors.blue.withOpacity(0.3)
                              : Colors.transparent,
                          border: isSelected
                              ? Border.all(color: Colors.blue, width: 3)
                              : null,
                        ),
                        child: isSelected
                            ? const Align(
                                alignment: Alignment.topRight,
                                child: Padding(
                                  padding: EdgeInsets.all(4),
                                  child: CircleAvatar(
                                    radius: 12,
                                    backgroundColor: Colors.blue,
                                    child: Icon(
                                      Icons.check,
                                      size: 16,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              )
                            : null,
                      ),
                  ],
                );
              },
            ),
          ),

          // File name
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              item.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
