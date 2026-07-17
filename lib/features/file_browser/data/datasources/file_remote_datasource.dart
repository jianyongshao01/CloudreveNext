import 'package:dio/dio.dart';

import '../../domain/entities/directory.dart';
import '../../domain/entities/file_item.dart';
import '../../domain/entities/share_link.dart';
import '../../domain/repositories/file_repository.dart';
import '../models/directory_response_model.dart';

/// Converts a file system path to Cloudreve v4 URI format.
/// e.g., "/" → "cloudreve://my/", "/Documents" → "cloudreve://my/Documents"
String pathToUri(String path) {
  if (path == '/' || path.isEmpty) return 'cloudreve://my/';
  // If already a cloudreve:// URI, return as-is
  if (path.startsWith('cloudreve://')) return path;
  final cleaned = path.startsWith('/') ? path.substring(1) : path;
  return 'cloudreve://my/$cleaned';
}

/// Converts a cloudreve:// URI back to a display path.
/// e.g., "cloudreve://my/" → "/", "cloudreve://my/Documents" → "/Documents"
String uriToPath(String uri) {
  if (uri.startsWith('cloudreve://my/')) {
    final path = uri.substring('cloudreve://my'.length);
    return path.isEmpty ? '/' : path;
  }
  if (uri.startsWith('cloudreve://my')) {
    return '/';
  }
  return uri;
}

class FileRemoteDatasource {
  final Dio dio;

  FileRemoteDatasource({required this.dio});

  Future<DirectoryEntity> listDirectory(String path) async {
    final uri = pathToUri(path);
    print('[DATASOURCE] listDirectory: path="$path", uri="$uri"');

    final allFiles = <FileItem>[];
    String? nextToken;
    int page = 0;

    do {
      final queryParams = <String, dynamic>{
        'uri': uri,
        'page_size': 100,
        'page': page.toString(),
        'order_by': 'name',
        'order_direction': 'asc',
      };
      if (nextToken != null && nextToken.isNotEmpty) {
        queryParams['next_page_token'] = nextToken;
      }

      final response = await dio.get('api/v4/file', queryParameters: queryParams);
      print('[DATASOURCE] Raw response type: ${response.data.runtimeType}');

      final data = response.data;
      if (data is Map<String, dynamic> && data['code'] == 0) {
        final result = DirectoryResponseModel.fromJson(data);
        allFiles.addAll(result.objects);
        nextToken = result.nextToken;
        print('[DATASOURCE] Got ${result.objects.length} files, nextToken="$nextToken"');
        if (nextToken.isEmpty || result.objects.isEmpty) {
          break;
        }
        page++;
      } else {
        final msg = data is Map ? (data['msg'] ?? 'Failed to list files') : 'Invalid response';
        throw Exception(msg);
      }
    } while (nextToken.isNotEmpty);

    print('[DATASOURCE] Total files: ${allFiles.length}');
    if (allFiles.isNotEmpty) {
      final first = allFiles.first;
      print('[DATASOURCE] First: name="${first.name}", type=${first.type}, path="${first.path}"');
    }

    return DirectoryEntity(objects: allFiles, policyId: '');
  }

  /// Create a folder in v4 format.
  /// POST /api/v4/file/create with {"type": "folder", "uri": "cloudreve://my/foldername", "error_on_conflict": true}
  Future<void> createDirectory(String path, String name) async {
    final parentUri = pathToUri(path);
    // v4: the uri for creating a folder is the FULL path including the new folder name
    final folderUri = parentUri.endsWith('/')
        ? '$parentUri$name'
        : '$parentUri/$name';
    print('[DATASOURCE] createDirectory: path="$path", name="$name", uri="$folderUri"');

    final response = await dio.post(
      'api/v4/file/create',
      data: {
        'type': 'folder',
        'uri': folderUri,
        'error_on_conflict': true,
      },
    );
    print('[DATASOURCE] createDirectory response: ${response.data}');

    final data = response.data;
    if (data is Map<String, dynamic> && data['code'] != 0) {
      throw Exception(data['msg'] ?? 'Failed to create directory');
    }
  }

  /// Delete files/folders in v4 format.
  /// DELETE /api/v4/file with {"uris": ["cloudreve://..."]}
  Future<void> deleteObjects({
    List<String> dirs = const [],
    List<String> items = const [],
  }) async {
    // Combine all URIs
    final uris = <String>[
      ...dirs.map(pathToUri),
      ...items, // items are already cloudreve:// URIs
    ];

    if (uris.isEmpty) return;

    print('[DATASOURCE] deleteObjects: uris=$uris');
    final response = await dio.delete(
      'api/v4/file',
      data: {
        'uris': uris,
      },
    );

    final data = response.data;
    if (data is Map<String, dynamic> && data['code'] != 0) {
      throw Exception(data['msg'] ?? '删除失败');
    }
    print('[DATASOURCE] deleteObjects: success');
  }

  /// Rename in v4 format.
  /// POST /api/v4/file/create with {"new_name": "...", "uri": "cloudreve://..."}
  Future<void> renameObject(String id, String newName) async {
    // In v4, we need the full URI, not just the ID
    // id might be a cloudreve:// URI or a file ID
    final uri = id.startsWith('cloudreve://') ? id : id;
    print('[DATASOURCE] renameObject: id="$id", newName="$newName"');

    final response = await dio.post(
      'api/v4/file/create',
      data: {
        'new_name': newName,
        'uri': uri,
      },
    );

    final data = response.data;
    if (data is Map<String, dynamic> && data['code'] != 0) {
      throw Exception(data['msg'] ?? 'Failed to rename');
    }
  }

  Future<ShareLink> createShare(ShareRequest request) async {
    final response = await dio.post(
      'api/v4/share',
      data: request.toJson(),
    );
    final data = response.data;
    if (data is Map<String, dynamic> && data['code'] == 0) {
      final shareData = data['data'] as Map<String, dynamic>?;
      return ShareLink(id: '', url: shareData?['url']?.toString() ?? '');
    }
    throw Exception(data is Map ? (data['msg'] ?? 'Failed to create share') : 'Invalid response');
  }

  Future<List<FileItem>> searchByType(String type) async {
    final allFiles = await _listAllFiles('/');
    if (type == 'all') return allFiles;

    return allFiles.where((file) {
      if (file.isDirectory) return false;
      final category = type == 'doc' ? 'document' : type;
      return file.fileCategory == category;
    }).toList();
  }

  /// Recursively list ALL files from all subdirectories.
  Future<List<FileItem>> _listAllFiles(String path) async {
    final List<FileItem> allFiles = [];
    final uri = pathToUri(path);
    final List<String> dirsToVisit = [uri];

    while (dirsToVisit.isNotEmpty) {
      final dirUri = dirsToVisit.removeAt(0);
      String? nextToken;
      int page = 0;

      do {
        final queryParams = <String, dynamic>{
          'uri': dirUri,
          'page_size': 100,
          'page': page.toString(),
          'order_by': 'name',
          'order_direction': 'asc',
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
            break;
          }
        } on DioException {
          break;
        }
      } while (nextToken.isNotEmpty);
    }

    return allFiles;
  }

  /// Get download URL in v4 format.
  /// POST /api/v4/file/url with {"uris": ["cloudreve://..."], "download": true}
  /// Response: {"data": {"urls": [{"url": "..."}], "expires": "..."}}
  Future<String> getDownloadUrl(String fileId) async {
    // fileId could be a cloudreve:// URI or a file ID
    final uri = fileId.startsWith('cloudreve://') ? fileId : fileId;

    final response = await dio.post('api/v4/file/url', data: {
      'uris': [uri],
      'download': true,
    });
    final data = response.data;
    if (data is Map<String, dynamic> && data['code'] == 0) {
      final urlData = data['data'];
      // v4 format: {"urls": [{"url": "..."}], "expires": "..."}
      if (urlData is Map<String, dynamic>) {
        final urls = urlData['urls'] as List<dynamic>?;
        if (urls != null && urls.isNotEmpty) {
          return urls[0]['url']?.toString() ?? '';
        }
      }
      // Fallback: direct string
      if (urlData is String) return urlData;
    }
    throw Exception(data is Map ? (data['msg'] ?? 'Failed to get download URL') : 'Invalid response');
  }
}
