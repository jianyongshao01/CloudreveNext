import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/dio_provider.dart';
import '../../data/datasources/file_remote_datasource.dart';
import '../../data/repositories/file_repository_impl.dart';
import '../../domain/entities/directory.dart';
import '../../domain/entities/file_filter.dart';
import '../../domain/entities/file_item.dart';
import '../../domain/entities/view_mode.dart';
import '../../domain/repositories/file_repository.dart';

final fileRemoteDatasourceProvider = Provider<FileRemoteDatasource>((ref) {
  return FileRemoteDatasource(dio: ref.watch(dioProvider));
});

final fileRepositoryProvider = Provider<FileRepository>((ref) {
  return FileRepositoryImpl(datasource: ref.watch(fileRemoteDatasourceProvider));
});

final currentPathProvider = StateProvider<String>((ref) => '/');

final directoryProvider = FutureProvider.family<DirectoryEntity, String>((ref, path) async {
  final repository = ref.watch(fileRepositoryProvider);
  return repository.listDirectory(path);
});

final fileFilterProvider = StateProvider<FileFilterType>((ref) => FileFilterType.all);

final viewModeProvider = StateProvider<ViewMode>((ref) => ViewMode.list);

final fileSelectionProvider = StateProvider<Set<String>>((ref) => {});

final filteredFilesProvider = Provider<List<FileItem>>((ref) {
  final path = ref.watch(currentPathProvider);
  final filter = ref.watch(fileFilterProvider);
  final directoryAsync = ref.watch(directoryProvider(path));

  return directoryAsync.when(
    data: (directory) {
      final files = directory.objects;
      if (filter == FileFilterType.all) {
        return files;
      }
      return files.where((file) {
        if (file.isDirectory) return true;
        return file.fileCategory == filter.name;
      }).toList();
    },
    loading: () => [],
    error: (_, __) => [],
  );
});

final searchFilesProvider = FutureProvider.family<List<FileItem>, String>((ref, type) async {
  final repository = ref.watch(fileRepositoryProvider);
  return repository.searchByType(type);
});
