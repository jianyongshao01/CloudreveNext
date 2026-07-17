import '../../domain/entities/directory.dart';
import '../../domain/entities/file_item.dart';
import '../../domain/entities/share_link.dart';
import '../../domain/repositories/file_repository.dart';
import '../datasources/file_remote_datasource.dart';

class FileRepositoryImpl implements FileRepository {
  final FileRemoteDatasource datasource;

  FileRepositoryImpl({required this.datasource});

  @override
  Future<DirectoryEntity> listDirectory(String path) {
    return datasource.listDirectory(path);
  }

  @override
  Future<void> createDirectory(String path, String name) {
    return datasource.createDirectory(path, name);
  }

  @override
  Future<void> deleteObjects({
    List<String> dirs = const [],
    List<String> items = const [],
  }) {
    return datasource.deleteObjects(dirs: dirs, items: items);
  }

  @override
  Future<void> renameObject(String id, String newName) {
    return datasource.renameObject(id, newName);
  }

  @override
  Future<ShareLink> createShare(ShareRequest request) {
    return datasource.createShare(request);
  }

  @override
  Future<List<FileItem>> searchByType(String type) {
    return datasource.searchByType(type);
  }

  @override
  Future<String> getDownloadUrl(String fileId) {
    return datasource.getDownloadUrl(fileId);
  }
}
