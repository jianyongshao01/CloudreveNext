enum DownloadStatus { pending, downloading, completed, failed, paused }

class DownloadTask {
  final String id;
  final String fileId;
  final String fileName;
  final String? downloadUrl;
  final int totalSize;
  final int downloadedSize;
  final DownloadStatus status;
  final String? localPath;
  final String? errorMessage;

  const DownloadTask({
    required this.id,
    required this.fileId,
    required this.fileName,
    this.downloadUrl,
    required this.totalSize,
    required this.downloadedSize,
    required this.status,
    this.localPath,
    this.errorMessage,
  });

  double get progress => totalSize > 0 ? downloadedSize / totalSize : 0;

  String get formattedProgress => '${(progress * 100).toStringAsFixed(1)}%';

  String get formattedSize {
    if (totalSize < 1024) return '$totalSize B';
    if (totalSize < 1024 * 1024) return '${(totalSize / 1024).toStringAsFixed(1)} KB';
    if (totalSize < 1024 * 1024 * 1024) {
      return '${(totalSize / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(totalSize / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  DownloadTask copyWith({
    String? id,
    String? fileId,
    String? fileName,
    String? downloadUrl,
    int? totalSize,
    int? downloadedSize,
    DownloadStatus? status,
    String? localPath,
    String? errorMessage,
  }) {
    return DownloadTask(
      id: id ?? this.id,
      fileId: fileId ?? this.fileId,
      fileName: fileName ?? this.fileName,
      downloadUrl: downloadUrl ?? this.downloadUrl,
      totalSize: totalSize ?? this.totalSize,
      downloadedSize: downloadedSize ?? this.downloadedSize,
      status: status ?? this.status,
      localPath: localPath ?? this.localPath,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}
