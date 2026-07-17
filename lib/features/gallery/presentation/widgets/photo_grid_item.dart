import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/gallery_item.dart';
import '../providers/gallery_provider.dart';

class PhotoGridItem extends StatelessWidget {
  final GalleryItem item;
  final bool isSelected;
  final bool isSelecting;
  final bool isSynced;
  final bool isUploading;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const PhotoGridItem({
    super.key,
    required this.item,
    this.isSelected = false,
    this.isSelecting = false,
    this.isSynced = false,
    this.isUploading = false,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AspectRatio(
        aspectRatio: 1.0,
        child: Consumer(
          builder: (context, ref, child) {
            final thumbnailUrlAsync = ref.watch(thumbnailUrlProvider(item.path));

            return Stack(
              fit: StackFit.expand,
              children: [
                // Photo thumbnail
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
                      child: const Icon(Icons.broken_image, color: Colors.grey),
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
                    child: const Icon(Icons.broken_image, color: Colors.grey),
                  ),
                ),

                // Sync status badge (bottom-left)
                if (isSynced || isUploading)
                  Positioned(
                    left: 4,
                    bottom: 4,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.5),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Icon(
                        isUploading
                            ? Icons.cloud_upload
                            : Icons.cloud_done,
                        size: 14,
                        color: isUploading ? Colors.orange[300] : Colors.white,
                      ),
                    ),
                  ),

                // Selection overlay
                if (isSelecting)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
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
    );
  }
}
