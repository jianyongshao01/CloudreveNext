import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/repositories/transfer_repository.dart';
import '../datasources/transfer_remote_datasource.dart';

final transferRepositoryProvider = Provider<TransferRepository>((ref) {
  final dataSource = ref.watch(transferRemoteDataSourceProvider);
  return TransferRepositoryImpl(dataSource);
});

class TransferRepositoryImpl implements TransferRepository {
  final TransferRemoteDataSource dataSource;

  TransferRepositoryImpl(this.dataSource);

  @override
  Future<String> getDownloadUrl(String fileId) async {
    return dataSource.getDownloadUrl(fileId);
  }

  @override
  Future<void> downloadFile(
      String fileId, String fileName, String savePath) async {
    final taskId = '${fileId}_${DateTime.now().millisecondsSinceEpoch}';
    return dataSource.downloadFile(fileId, fileName, savePath, taskId);
  }

  @override
  Future<void> downloadFileFromUrl(
      String downloadUrl, String savePath, String taskId,
      {void Function(int received, int total)? onProgress}) async {
    return dataSource.downloadFileFromUrl(downloadUrl, savePath, taskId,
        onProgress: onProgress);
  }

  @override
  Future<void> uploadFile(
      String filePath, String targetPath, String policyId) async {
    final taskId = '${filePath}_${DateTime.now().millisecondsSinceEpoch}';
    return dataSource.uploadFile(filePath, targetPath, policyId, taskId);
  }

  @override
  Stream<double> getUploadProgress(String taskId) {
    return Stream.periodic(const Duration(milliseconds: 500), (_) {
      return dataSource.getUploadProgress(taskId);
    });
  }

  @override
  Stream<double> getDownloadProgress(String taskId) {
    return Stream.periodic(const Duration(milliseconds: 500), (_) {
      return dataSource.getDownloadProgress(taskId);
    });
  }

  @override
  Future<void> pauseDownload(String taskId) async {
    dataSource.pauseDownload(taskId);
  }

  @override
  Future<void> resumeDownload(String taskId) async {
    // Resume requires re-initiating the download
    // This would need to be handled at a higher level with task state
  }

  @override
  Future<void> cancelDownload(String taskId) async {
    dataSource.cancelDownload(taskId);
  }
}
