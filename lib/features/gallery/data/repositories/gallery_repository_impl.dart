import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/gallery_item.dart';
import '../../domain/repositories/gallery_repository.dart';
import '../datasources/gallery_remote_datasource.dart';

final galleryRepositoryProvider = Provider<GalleryRepository>((ref) {
  final dataSource = ref.watch(galleryRemoteDataSourceProvider);
  return GalleryRepositoryImpl(dataSource);
});

class GalleryRepositoryImpl implements GalleryRepository {
  final GalleryRemoteDataSource dataSource;

  GalleryRepositoryImpl(this.dataSource);

  @override
  Future<List<GalleryItem>> getPhotos() async {
    return dataSource.getPhotos();
  }

  @override
  Future<List<GalleryItem>> getVideos() async {
    return dataSource.getVideos();
  }

  @override
  Future<String> getThumbnailUrl(String fileUri) async {
    return dataSource.getThumbnailUrl(fileUri);
  }

  @override
  Future<String> getDownloadUrl(String fileId) async {
    return dataSource.getDownloadUrl(fileId);
  }
}
