import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/gallery_item.dart';
import '../../domain/entities/timeline_group.dart';
import '../../data/repositories/gallery_repository_impl.dart';

final photosProvider = FutureProvider<List<GalleryItem>>((ref) async {
  final repository = ref.watch(galleryRepositoryProvider);
  return repository.getPhotos();
});

final videosProvider = FutureProvider<List<GalleryItem>>((ref) async {
  final repository = ref.watch(galleryRepositoryProvider);
  return repository.getVideos();
});

final photoTimelineProvider = Provider<List<TimelineGroup>>((ref) {
  final photosAsync = ref.watch(photosProvider);
  return photosAsync.when(
    data: (photos) => TimelineGrouper.groupByDate(photos),
    loading: () => [],
    error: (_, __) => [],
  );
});

final videoTimelineProvider = Provider<List<TimelineGroup>>((ref) {
  final videosAsync = ref.watch(videosProvider);
  return videosAsync.when(
    data: (videos) => TimelineGrouper.groupByMonth(videos),
    loading: () => [],
    error: (_, __) => [],
  );
});

final thumbnailUrlProvider =
    FutureProvider.family<String, String>((ref, fileUri) async {
  final repository = ref.watch(galleryRepositoryProvider);
  return repository.getThumbnailUrl(fileUri);
});
