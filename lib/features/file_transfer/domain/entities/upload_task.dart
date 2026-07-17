enum UploadStatus { pending, uploading, completed, failed, paused }

class UploadTask {
  final String id;
  final String fileName;
  final String filePath;
  final int totalSize;
  final int uploadedSize;
  final UploadStatus status;
  final String? errorMessage;
  final String? sessionId;
  final int chunkSize;
  final int uploadedChunks;
  final int totalChunks;

  const UploadTask({
    required this.id,
    required this.fileName,
    required this.filePath,
    required this.totalSize,
    required this.uploadedSize,
    required this.status,
    this.errorMessage,
    this.sessionId,
    required this.chunkSize,
    required this.uploadedChunks,
    required this.totalChunks,
  });

  double get progress => totalSize > 0 ? uploadedSize / totalSize : 0;

  String get formattedProgress => '${(progress * 100).toStringAsFixed(1)}%';

  String get formattedSize {
    if (totalSize < 1024) return '$totalSize B';
    if (totalSize < 1024 * 1024) return '${(totalSize / 1024).toStringAsFixed(1)} KB';
    if (totalSize < 1024 * 1024 * 1024) {
      return '${(totalSize / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(totalSize / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  UploadTask copyWith({
    String? id,
    String? fileName,
    String? filePath,
    int? totalSize,
    int? uploadedSize,
    UploadStatus? status,
    String? errorMessage,
    String? sessionId,
    int? chunkSize,
    int? uploadedChunks,
    int? totalChunks,
  }) {
    return UploadTask(
      id: id ?? this.id,
      fileName: fileName ?? this.fileName,
      filePath: filePath ?? this.filePath,
      totalSize: totalSize ?? this.totalSize,
      uploadedSize: uploadedSize ?? this.uploadedSize,
      status: status ?? this.status,
      errorMessage: errorMessage ?? this.errorMessage,
      sessionId: sessionId ?? this.sessionId,
      chunkSize: chunkSize ?? this.chunkSize,
      uploadedChunks: uploadedChunks ?? this.uploadedChunks,
      totalChunks: totalChunks ?? this.totalChunks,
    );
  }
}
