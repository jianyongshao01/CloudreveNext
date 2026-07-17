import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/download_task.dart';
import '../../domain/entities/upload_task.dart';
import '../../domain/repositories/transfer_repository.dart';
import '../../data/datasources/transfer_remote_datasource.dart';
import '../../data/repositories/transfer_repository_impl.dart';

final transferRepositoryProvider = Provider<TransferRepository>((ref) {
  final dataSource = ref.watch(transferRemoteDataSourceProvider);
  return TransferRepositoryImpl(dataSource);
});

class DownloadManagerState {
  final List<DownloadTask> activeDownloads;
  final List<DownloadTask> completedDownloads;
  final List<DownloadTask> failedDownloads;

  DownloadManagerState({
    this.activeDownloads = const [],
    this.completedDownloads = const [],
    this.failedDownloads = const [],
  });

  DownloadManagerState copyWith({
    List<DownloadTask>? activeDownloads,
    List<DownloadTask>? completedDownloads,
    List<DownloadTask>? failedDownloads,
  }) {
    return DownloadManagerState(
      activeDownloads: activeDownloads ?? this.activeDownloads,
      completedDownloads: completedDownloads ?? this.completedDownloads,
      failedDownloads: failedDownloads ?? this.failedDownloads,
    );
  }
}

class DownloadManagerNotifier extends StateNotifier<DownloadManagerState> {
  final TransferRepository repository;

  DownloadManagerNotifier(this.repository) : super(DownloadManagerState());

  Future<void> startDownload(
      String fileId, String fileName, String savePath) async {
    final taskId = '${fileId}_${DateTime.now().millisecondsSinceEpoch}';
    final task = DownloadTask(
      id: taskId,
      fileId: fileId,
      fileName: fileName,
      totalSize: 0,
      downloadedSize: 0,
      status: DownloadStatus.pending,
      localPath: savePath,
    );

    state = state.copyWith(
      activeDownloads: [...state.activeDownloads, task],
    );

    try {
      // Step 1: Get download URL
      final downloadUrl = await repository.getDownloadUrl(fileId);
      _updateTask(taskId,
          status: DownloadStatus.downloading, downloadUrl: downloadUrl);

      // Step 2: Download with progress tracking
      await repository.downloadFileFromUrl(
        downloadUrl,
        savePath,
        taskId,
        onProgress: (received, total) {
          _updateTask(taskId,
              status: DownloadStatus.downloading,
              totalSize: total,
              downloadedSize: received);
        },
      );

      // Step 3: Move to completed
      _moveToCompleted(taskId);
    } catch (e) {
      final errMsg = e.toString();
      if (errMsg.contains('paused') || errMsg.contains('Paused')) {
        // User paused — keep in active as paused
        _updateTask(taskId, status: DownloadStatus.paused);
      } else if (errMsg.contains('cancelled') || errMsg.contains('Cancelled')) {
        // User cancelled — remove from active entirely
        state = state.copyWith(
          activeDownloads:
              state.activeDownloads.where((t) => t.id != taskId).toList(),
        );
      } else {
        _updateTask(taskId,
            status: DownloadStatus.failed, errorMessage: errMsg);
        _moveToFailed(taskId);
      }
    }
  }

  Future<void> pauseDownload(String taskId) async {
    repository.pauseDownload(taskId);
    // Don't remove from active — just update status.
    // The startDownload catch will also set it to paused (idempotent).
    _updateTask(taskId, status: DownloadStatus.paused);
  }

  Future<void> resumeDownload(String taskId) async {
    final task = state.activeDownloads.firstWhere((t) => t.id == taskId);
    _updateTask(taskId, status: DownloadStatus.downloading);

    try {
      // Re-fetch URL and restart download from beginning
      final downloadUrl = await repository.getDownloadUrl(task.fileId);
      _updateTask(taskId, status: DownloadStatus.downloading, downloadUrl: downloadUrl);

      await repository.downloadFileFromUrl(
        downloadUrl,
        task.localPath ?? '',
        taskId,
        onProgress: (received, total) {
          _updateTask(taskId,
              status: DownloadStatus.downloading,
              totalSize: total,
              downloadedSize: received);
        },
      );
      _moveToCompleted(taskId);
    } catch (e) {
      final errMsg = e.toString();
      if (errMsg.contains('paused') || errMsg.contains('Paused')) {
        _updateTask(taskId, status: DownloadStatus.paused);
      } else if (errMsg.contains('cancelled') || errMsg.contains('Cancelled')) {
        state = state.copyWith(
          activeDownloads:
              state.activeDownloads.where((t) => t.id != taskId).toList(),
        );
      } else {
        _updateTask(taskId,
            status: DownloadStatus.failed, errorMessage: errMsg);
        _moveToFailed(taskId);
      }
    }
  }

  /// Cancel an active download (remove from active list entirely)
  Future<void> cancelDownload(String taskId) async {
    repository.cancelDownload(taskId);
    state = state.copyWith(
      activeDownloads:
          state.activeDownloads.where((t) => t.id != taskId).toList(),
    );
  }

  /// Remove a completed download record (just the record, keep the file)
  void removeCompletedDownload(String taskId, {bool deleteFile = false}) {
    final task = state.completedDownloads.firstWhere((t) => t.id == taskId);
    if (deleteFile && task.localPath != null) {
      try {
        final file = File(task.localPath!);
        if (file.existsSync()) file.deleteSync();
      } catch (_) {}
    }
    state = state.copyWith(
      completedDownloads:
          state.completedDownloads.where((t) => t.id != taskId).toList(),
    );
  }

  /// Remove a failed download record
  void removeFailedDownload(String taskId) {
    state = state.copyWith(
      failedDownloads:
          state.failedDownloads.where((t) => t.id != taskId).toList(),
    );
  }

  void _updateTask(
    String taskId, {
    DownloadStatus? status,
    String? downloadUrl,
    String? errorMessage,
    int? totalSize,
    int? downloadedSize,
  }) {
    final updatedDownloads = state.activeDownloads.map((task) {
      if (task.id == taskId) {
        return task.copyWith(
          status: status,
          downloadUrl: downloadUrl,
          errorMessage: errorMessage,
          totalSize: totalSize,
          downloadedSize: downloadedSize,
        );
      }
      return task;
    }).toList();

    state = state.copyWith(activeDownloads: updatedDownloads);
  }

  void _moveToCompleted(String taskId) {
    final task = state.activeDownloads.firstWhere((t) => t.id == taskId);
    final completedTask = task.copyWith(status: DownloadStatus.completed);

    state = state.copyWith(
      activeDownloads:
          state.activeDownloads.where((t) => t.id != taskId).toList(),
      completedDownloads: [...state.completedDownloads, completedTask],
    );
  }

  void _moveToFailed(String taskId) {
    final task = state.activeDownloads.firstWhere((t) => t.id == taskId);
    final failedTask = task.copyWith(status: DownloadStatus.failed);

    state = state.copyWith(
      activeDownloads:
          state.activeDownloads.where((t) => t.id != taskId).toList(),
      failedDownloads: [...state.failedDownloads, failedTask],
    );
  }
}

final downloadManagerProvider = StateNotifierProvider<DownloadManagerNotifier,
    DownloadManagerState>((ref) {
  final repository = ref.watch(transferRepositoryProvider);
  return DownloadManagerNotifier(repository);
});

class UploadManagerState {
  final List<UploadTask> activeUploads;
  final List<UploadTask> completedUploads;
  final List<UploadTask> failedUploads;

  UploadManagerState({
    this.activeUploads = const [],
    this.completedUploads = const [],
    this.failedUploads = const [],
  });

  UploadManagerState copyWith({
    List<UploadTask>? activeUploads,
    List<UploadTask>? completedUploads,
    List<UploadTask>? failedUploads,
  }) {
    return UploadManagerState(
      activeUploads: activeUploads ?? this.activeUploads,
      completedUploads: completedUploads ?? this.completedUploads,
      failedUploads: failedUploads ?? this.failedUploads,
    );
  }
}

class UploadManagerNotifier extends StateNotifier<UploadManagerState> {
  final TransferRepository repository;

  UploadManagerNotifier(this.repository) : super(UploadManagerState());

  Future<void> startUpload(
      String filePath, String targetPath, String policyId) async {
    final taskId = '${filePath}_${DateTime.now().millisecondsSinceEpoch}';
    final fileName = filePath.split('/').last;

    final task = UploadTask(
      id: taskId,
      fileName: fileName,
      filePath: filePath,
      totalSize: 0,
      uploadedSize: 0,
      status: UploadStatus.pending,
      chunkSize: 1024 * 1024 * 4,
      uploadedChunks: 0,
      totalChunks: 0,
    );

    state = state.copyWith(
      activeUploads: [...state.activeUploads, task],
    );

    try {
      _updateTask(taskId, status: UploadStatus.uploading);
      await repository.uploadFile(filePath, targetPath, policyId);
      _moveToCompleted(taskId);
    } catch (e) {
      _updateTask(taskId,
          status: UploadStatus.failed, errorMessage: e.toString());
      _moveToFailed(taskId);
    }
  }

  void _updateTask(
    String taskId, {
    UploadStatus? status,
    String? errorMessage,
  }) {
    final updatedUploads = state.activeUploads.map((task) {
      if (task.id == taskId) {
        return task.copyWith(
          status: status,
          errorMessage: errorMessage,
        );
      }
      return task;
    }).toList();

    state = state.copyWith(activeUploads: updatedUploads);
  }

  void _moveToCompleted(String taskId) {
    final task = state.activeUploads.firstWhere((t) => t.id == taskId);
    final completedTask = task.copyWith(status: UploadStatus.completed);

    state = state.copyWith(
      activeUploads:
          state.activeUploads.where((t) => t.id != taskId).toList(),
      completedUploads: [...state.completedUploads, completedTask],
    );
  }

  void _moveToFailed(String taskId) {
    final task = state.activeUploads.firstWhere((t) => t.id == taskId);
    final failedTask = task.copyWith(status: UploadStatus.failed);

    state = state.copyWith(
      activeUploads:
          state.activeUploads.where((t) => t.id != taskId).toList(),
      failedUploads: [...state.failedUploads, failedTask],
    );
  }
}

final uploadManagerProvider =
    StateNotifierProvider<UploadManagerNotifier, UploadManagerState>((ref) {
  final repository = ref.watch(transferRepositoryProvider);
  return UploadManagerNotifier(repository);
});
