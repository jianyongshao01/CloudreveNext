import '../entities/directory.dart';
import '../entities/file_item.dart';
import '../entities/share_link.dart';

class ShareRequest {
  final String id;
  final bool isDir;
  final String? password;
  final int expire;
  final int downloads;
  final bool preview;

  const ShareRequest({
    required this.id,
    required this.isDir,
    this.password,
    required this.expire,
    required this.downloads,
    required this.preview,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'is_dir': isDir,
      if (password != null) 'password': password,
      'expire': expire,
      'downloads': downloads,
      'preview': preview,
    };
  }
}

abstract class FileRepository {
  Future<DirectoryEntity> listDirectory(String path);
  Future<void> createDirectory(String path, String name);
  Future<void> deleteObjects({List<String> dirs = const [], List<String> items = const []});
  Future<void> renameObject(String id, String newName);
  Future<ShareLink> createShare(ShareRequest request);
  Future<List<FileItem>> searchByType(String type);
  Future<String> getDownloadUrl(String fileId);
}
