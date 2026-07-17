import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/api/dio_provider.dart';
import '../../../../core/network/cookie_interceptor.dart';
import '../../domain/entities/gallery_item.dart';
import '../../../file_browser/data/models/directory_response_model.dart';
import '../../../file_browser/domain/entities/file_item.dart';

final galleryRemoteDataSourceProvider = Provider<GalleryRemoteDataSource>((ref) {
  final dio = ref.watch(dioProvider);
  return GalleryRemoteDataSource(dio);
});

class GalleryRemoteDataSource {
  final Dio dio;

  GalleryRemoteDataSource(this.dio);

  static const _imageExtensions = {
    'jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp', 'heic', 'heif', 'svg', 'ico',
  };
  static const _videoExtensions = {
    'mp4', 'avi', 'mkv', 'mov', 'wmv', 'flv', 'webm', 'm4v', 'ts', 'mpg', 'mpeg', '3gp',
  };

  bool _isImage(String name) {
    final ext = name.split('.').last.toLowerCase();
    return _imageExtensions.contains(ext);
  }

  bool _isVideo(String name) {
    final ext = name.split('.').last.toLowerCase();
    return _videoExtensions.contains(ext);
  }

  Future<List<GalleryItem>> getPhotos() async {
    try {
      final allFiles = await _listAllFilesRecursive('cloudreve://my/');
      // Filter: only image files
      return allFiles
          .where((item) => !item.isDirectory && _isImage(item.name))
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
    } on DioException catch (e) {
      if (CookieInterceptor.isTokenExpiredError(e)) {
        throw Exception('登录已失效');
      }
      throw Exception('Network error: ${e.message}');
    }
  }

  Future<List<GalleryItem>> getVideos() async {
    try {
      final allFiles = await _listAllFilesRecursive('cloudreve://my/');
      // Filter: only video files
      return allFiles
          .where((item) => !item.isDirectory && _isVideo(item.name))
          .map((f) => GalleryItem(
                id: f.id,
                name: f.name,
                path: f.path,
                size: f.size,
                type: 'video',
                date: f.updatedAt,
                createDate: f.createdAt,
                sourceEnabled: f.sourceEnabled,
              ))
          .toList();
    } on DioException catch (e) {
      if (CookieInterceptor.isTokenExpiredError(e)) {
        throw Exception('登录已失效');
      }
      throw Exception('Network error: ${e.message}');
    }
  }

  /// Recursively list ALL files from all subdirectories.
  /// This ensures files in nested folders (e.g. 手机备份/照片/) are found.
  Future<List<FileItem>> _listAllFilesRecursive(String rootUri) async {
    final List<FileItem> allFiles = [];
    final List<String> dirsToVisit = [rootUri];

    while (dirsToVisit.isNotEmpty) {
      final dirUri = dirsToVisit.removeAt(0);
      String? nextToken;
      int page = 0;

      // Paginate through current directory
      do {
        final queryParams = <String, dynamic>{
          'uri': dirUri,
          'page_size': 100,
          'page': page.toString(),
          'order_by': 'created_at',
          'order_direction': 'desc',
        };
        if (nextToken != null && nextToken.isNotEmpty) {
          queryParams['next_page_token'] = nextToken;
        }

        try {
          final response = await dio.get('api/v4/file', queryParameters: queryParams);
          final data = response.data;

          if (data is Map<String, dynamic> && data['code'] == 0) {
            final result = DirectoryResponseModel.fromJson(data);
            for (final item in result.objects) {
              if (item.isDirectory) {
                // Build child directory URI for recursive traversal
                final childUri = dirUri.endsWith('/')
                    ? '$dirUri${item.name}'
                    : '$dirUri/${item.name}';
                dirsToVisit.add(childUri);
              } else {
                allFiles.add(item);
              }
            }
            nextToken = result.nextToken;
            if (nextToken.isEmpty || result.objects.isEmpty) {
              break;
            }
            page++;
          } else {
            // Skip this directory on error
            break;
          }
        } on DioException {
          // Skip this directory on network error
          break;
        }
      } while (nextToken.isNotEmpty);
    }

    return allFiles;
  }

  /// Get thumbnail URL via Cloudreve v4 API.
  /// GET /api/v4/file/thumb?uri=cloudreve://...
  /// Response: {"data": {"url": "...", "expires": "..."}, "code": 0}
  Future<String> getThumbnailUrl(String fileUri) async {
    try {
      final response = await dio.get('api/v4/file/thumb', queryParameters: {
        'uri': fileUri,
      });
      final data = response.data;

      if (data is Map<String, dynamic> && data['code'] == 0) {
        final thumbData = data['data'];
        if (thumbData is Map<String, dynamic>) {
          return thumbData['url']?.toString() ?? '';
        }
        if (thumbData is String) return thumbData;
      }
      // Fallback: if thumb API fails, try download URL
      return await getDownloadUrl(fileUri);
    } on DioException catch (e) {
      // Fallback to download URL
      try {
        return await getDownloadUrl(fileUri);
      } catch (_) {
        throw Exception('Failed to get thumbnail: ${e.message}');
      }
    }
  }

  /// Get download URL in v4 format.
  /// POST /api/v4/file/url with {"uris": ["cloudreve://..."], "download": true}
  Future<String> getDownloadUrl(String fileUri) async {
    try {
      final response = await dio.post('api/v4/file/url', data: {
        'uris': [fileUri],
        'download': true,
      });
      final data = response.data;

      if (data is Map<String, dynamic> && data['code'] == 0) {
        final urlData = data['data'];
        if (urlData is Map<String, dynamic>) {
          final urls = urlData['urls'] as List<dynamic>?;
          if (urls != null && urls.isNotEmpty) {
            return urls[0]['url']?.toString() ?? '';
          }
        }
        if (urlData is String) return urlData;
      }
      throw Exception(data is Map ? (data['msg'] ?? 'Failed to get download URL') : 'Invalid response');
    } on DioException catch (e) {
      if (CookieInterceptor.isTokenExpiredError(e)) {
        throw Exception('登录已失效');
      }
      throw Exception('Network error: ${e.message}');
    }
  }
}
