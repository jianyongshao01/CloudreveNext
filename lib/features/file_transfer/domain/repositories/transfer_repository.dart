abstract class TransferRepository {
  Future<String> getDownloadUrl(String fileId);
  Future<void> downloadFile(String fileId, String fileName, String savePath);
  Future<void> downloadFileFromUrl(String downloadUrl, String savePath, String taskId, {void Function(int received, int total)? onProgress});
  Future<void> uploadFile(String filePath, String targetPath, String policyId);
  Stream<double> getUploadProgress(String taskId);
  Stream<double> getDownloadProgress(String taskId);
  Future<void> pauseDownload(String taskId);
  Future<void> resumeDownload(String taskId);
  Future<void> cancelDownload(String taskId);
}
