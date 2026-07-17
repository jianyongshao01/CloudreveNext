import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/api/dio_provider.dart';

final transferRemoteDataSourceProvider =
    Provider<TransferRemoteDataSource>((ref) {
  final dio = ref.watch(dioProvider);
  return TransferRemoteDataSource(dio);
});

class TransferRemoteDataSource {
  final Dio dio;
  final Map<String, CancelToken> _cancelTokens = {};
  final Map<String, double> _uploadProgress = {};
  final Map<String, double> _downloadProgress = {};

  TransferRemoteDataSource(this.dio);

  Future<String> getDownloadUrl(String fileUri) async {
    try {
      final response = await dio.post('api/v4/file/url', data: {
        'uris': [fileUri],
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
        if (urlData is String) return urlData;
      }
      throw Exception(data is Map ? (data['msg'] ?? 'Failed to get download URL') : 'Invalid response');
    } on DioException catch (e) {
      throw Exception('Network error: ${e.message}');
    }
  }

  Future<void> downloadFile(
    String fileId,
    String fileName,
    String savePath,
    String taskId,
  ) async {
    final downloadUrl = await getDownloadUrl(fileId);
    return downloadFileFromUrl(downloadUrl, savePath, taskId);
  }

  /// Download from a pre-fetched URL with progress tracking.
  Future<void> downloadFileFromUrl(
    String downloadUrl,
    String savePath,
    String taskId, {
    void Function(int received, int total)? onProgress,
  }) async {
    final cancelToken = CancelToken();
    _cancelTokens[taskId] = cancelToken;

    try {
      await dio.download(
        downloadUrl,
        savePath,
        cancelToken: cancelToken,
        onReceiveProgress: (received, total) {
          if (total > 0) {
            _downloadProgress[taskId] = received / total;
          }
          onProgress?.call(received, total);
        },
      );
    } on DioException catch (e) {
      if (e.type == DioExceptionType.cancel) {
        // Check if it was a pause or a full cancel
        final errorMsg = e.error?.toString() ?? '';
        if (errorMsg.contains('Paused')) {
          throw Exception('Download paused');
        }
        throw Exception('Download cancelled');
      }
      throw Exception('Download failed: ${e.message}');
    } finally {
      _cancelTokens.remove(taskId);
      _downloadProgress.remove(taskId);
    }
  }

  Future<void> uploadFile(
    String filePath,
    String targetPath,
    String policyId,
    String taskId,
  ) async {
    final file = File(filePath);
    final fileName = file.path.split('/').last;
    final fileSize = await file.length();
    final lastModified = file.lastModifiedSync().millisecondsSinceEpoch;

    const chunkSize = 1024 * 1024 * 4; // 4MB chunks
    final totalChunks = (fileSize / chunkSize).ceil();
    final cancelToken = CancelToken();
    _cancelTokens[taskId] = cancelToken;

    try {
      // Step 1: Initiate upload
      final initResponse = await dio.put(
        'api/v4/file/upload',
        data: {
          'last_modified': lastModified,
          'name': fileName,
          'path': targetPath,
          'policy_id': policyId,
          'size': fileSize,
        },
      );

      final initData = initResponse.data;
      if (initData['code'] != 0) {
        throw Exception(initData['msg'] ?? 'Failed to initiate upload');
      }

      final sessionId = initData['data']['session_id']?.toString() ?? '';

      // Step 2: Upload chunks
      int uploadedSize = 0;
      for (int i = 0; i < totalChunks; i++) {
        final start = i * chunkSize;
        final end = (start + chunkSize > fileSize) ? fileSize : start + chunkSize;
        final chunkLength = end - start;

        final chunkResponse = await dio.post(
          'api/v4/file/upload/$sessionId/$i',
          data: file.openRead(start, end),
          options: Options(
            headers: {
              Headers.contentLengthHeader: chunkLength,
            },
          ),
          cancelToken: cancelToken,
          onSendProgress: (sent, total) {
            final progress = (uploadedSize + sent) / fileSize;
            _uploadProgress[taskId] = progress;
          },
        );

        if (chunkResponse.data['code'] != 0) {
          throw Exception(chunkResponse.data['msg'] ?? 'Chunk upload failed');
        }

        uploadedSize += chunkLength;
      }
    } on DioException catch (e) {
      if (e.type == DioExceptionType.cancel) {
        throw Exception('Upload cancelled');
      }
      throw Exception('Upload failed: ${e.message}');
    } finally {
      _cancelTokens.remove(taskId);
      _uploadProgress.remove(taskId);
    }
  }

  double getUploadProgress(String taskId) {
    return _uploadProgress[taskId] ?? 0.0;
  }

  double getDownloadProgress(String taskId) {
    return _downloadProgress[taskId] ?? 0.0;
  }

  void pauseDownload(String taskId) {
    _cancelTokens[taskId]?.cancel('Paused by user');
    _cancelTokens.remove(taskId);
  }

  void cancelDownload(String taskId) {
    _cancelTokens[taskId]?.cancel('Cancelled by user');
    _cancelTokens.remove(taskId);
    _downloadProgress.remove(taskId);
  }
}
