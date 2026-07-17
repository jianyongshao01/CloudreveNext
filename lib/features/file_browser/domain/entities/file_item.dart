class FileItem {
  final String id;
  final String name;
  final String path; // cloudreve:// URI in v4
  final int size;
  final int type; // 0 = file, 1 = folder (v4 numeric format)
  final String createdAt;
  final String updatedAt;
  // Optional fields (may not be present in v4)
  final String pic;
  final bool sourceEnabled;

  const FileItem({
    required this.id,
    required this.name,
    required this.path,
    required this.size,
    required this.type,
    required this.createdAt,
    required this.updatedAt,
    this.pic = '',
    this.sourceEnabled = false,
  });

  /// v4: type == 1 means folder
  bool get isDirectory => type == 1;

  String? get imageWidth => pic.isEmpty ? null : pic.split(',').first;

  String? get imageHeight => pic.isEmpty ? null : pic.split(',').last;

  String get extension {
    final dotIndex = name.lastIndexOf('.');
    if (dotIndex == -1 || dotIndex == name.length - 1) return '';
    return name.substring(dotIndex + 1).toLowerCase();
  }

  String get fileCategory {
    if (isDirectory) return 'dir';
    final ext = extension;
    if (['jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp', 'svg', 'ico', 'heic', 'heif'].contains(ext)) {
      return 'image';
    }
    if (['mp4', 'avi', 'mkv', 'mov', 'wmv', 'flv', 'webm', 'm4v', 'ts', 'mpg', 'mpeg', '3gp'].contains(ext)) {
      return 'video';
    }
    if (['mp3', 'wav', 'flac', 'aac', 'ogg', 'wma', 'm4a'].contains(ext)) {
      return 'audio';
    }
    if (['doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx', 'pdf', 'txt', 'csv', 'md', 'rtf'].contains(ext)) {
      return 'document';
    }
    if (['zip', 'rar', '7z', 'tar', 'gz', 'bz2'].contains(ext)) {
      return 'archive';
    }
    return 'other';
  }

  String get formattedSize {
    if (isDirectory) return '--';
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)} KB';
    if (size < 1024 * 1024 * 1024) {
      return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(size / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  FileItem copyWith({
    String? id,
    String? name,
    String? path,
    int? size,
    int? type,
    String? createdAt,
    String? updatedAt,
    String? pic,
    bool? sourceEnabled,
  }) {
    return FileItem(
      id: id ?? this.id,
      name: name ?? this.name,
      path: path ?? this.path,
      size: size ?? this.size,
      type: type ?? this.type,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      pic: pic ?? this.pic,
      sourceEnabled: sourceEnabled ?? this.sourceEnabled,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FileItem &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}
