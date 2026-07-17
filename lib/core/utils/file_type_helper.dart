import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Supported file types.
enum FileType {
  folder,
  document,
  image,
  video,
  audio,
  archive,
  code,
  unknown,
}

/// Utility class for determining file type from file name and mapping to icons/colors.
class FileTypeHelper {
  FileTypeHelper._();

  /// Map of file extensions to [FileType].
  static const Map<String, FileType> _extensionMap = {
    // Documents
    'doc': FileType.document,
    'docx': FileType.document,
    'pdf': FileType.document,
    'ppt': FileType.document,
    'pptx': FileType.document,
    'xls': FileType.document,
    'xlsx': FileType.document,
    'txt': FileType.document,
    'md': FileType.document,
    'rtf': FileType.document,
    'csv': FileType.document,

    // Images
    'jpg': FileType.image,
    'jpeg': FileType.image,
    'png': FileType.image,
    'gif': FileType.image,
    'bmp': FileType.image,
    'svg': FileType.image,
    'webp': FileType.image,
    'ico': FileType.image,
    'heic': FileType.image,
    'heif': FileType.image,
    'raw': FileType.image,
    'tiff': FileType.image,

    // Videos
    'mp4': FileType.video,
    'avi': FileType.video,
    'mkv': FileType.video,
    'mov': FileType.video,
    'wmv': FileType.video,
    'flv': FileType.video,
    'webm': FileType.video,
    'm4v': FileType.video,
    '3gp': FileType.video,
    'ts': FileType.video,

    // Audio
    'mp3': FileType.audio,
    'wav': FileType.audio,
    'flac': FileType.audio,
    'aac': FileType.audio,
    'ogg': FileType.audio,
    'wma': FileType.audio,
    'm4a': FileType.audio,
    'ape': FileType.audio,

    // Archives
    'zip': FileType.archive,
    'rar': FileType.archive,
    '7z': FileType.archive,
    'tar': FileType.archive,
    'gz': FileType.archive,
    'bz2': FileType.archive,
    'xz': FileType.archive,

    // Code
    'dart': FileType.code,
    'js': FileType.code,
    'jsx': FileType.code,
    'tsx': FileType.code,
    'py': FileType.code,
    'java': FileType.code,
    'kt': FileType.code,
    'swift': FileType.code,
    'c': FileType.code,
    'cpp': FileType.code,
    'h': FileType.code,
    'go': FileType.code,
    'rs': FileType.code,
    'rb': FileType.code,
    'php': FileType.code,
    'html': FileType.code,
    'css': FileType.code,
    'scss': FileType.code,
    'less': FileType.code,
    'json': FileType.code,
    'xml': FileType.code,
    'yaml': FileType.code,
    'yml': FileType.code,
    'sh': FileType.code,
    'sql': FileType.code,
  };

  /// Determines the [FileType] from a file name.
  static FileType getFileType(String fileName) {
    final extension = fileName.split('.').last.toLowerCase();
    return _extensionMap[extension] ?? FileType.unknown;
  }

  /// Returns the appropriate [IconData] for the given [FileType].
  static IconData getFileIcon(FileType type) {
    switch (type) {
      case FileType.folder:
        return Icons.folder;
      case FileType.document:
        return Icons.description;
      case FileType.image:
        return Icons.image;
      case FileType.video:
        return Icons.video_file;
      case FileType.audio:
        return Icons.audio_file;
      case FileType.archive:
        return Icons.archive;
      case FileType.code:
        return Icons.code;
      case FileType.unknown:
        return Icons.insert_drive_file;
    }
  }

  /// Returns the appropriate [Color] for the given [FileType].
  static Color getFileColor(FileType type) {
    switch (type) {
      case FileType.folder:
        return AppColors.folderColor;
      case FileType.document:
        return AppColors.documentColor;
      case FileType.image:
        return AppColors.imageColor;
      case FileType.video:
        return AppColors.videoColor;
      case FileType.audio:
        return AppColors.audioColor;
      case FileType.archive:
        return AppColors.archiveColor;
      case FileType.code:
        return AppColors.codeColor;
      case FileType.unknown:
        return AppColors.unknownColor;
    }
  }
}
