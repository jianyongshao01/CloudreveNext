import '../entities/gallery_item.dart';

abstract class GalleryRepository {
  Future<List<GalleryItem>> getPhotos();
  Future<List<GalleryItem>> getVideos();
  Future<String> getThumbnailUrl(String fileUri);
  Future<String> getDownloadUrl(String fileUri);
}
