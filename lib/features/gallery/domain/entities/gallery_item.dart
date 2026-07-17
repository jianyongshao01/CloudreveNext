class GalleryItem {
  final String id;
  final String name;
  final String path;
  final int size;
  final String type;
  final String date;
  final String createDate;
  final bool sourceEnabled;
  final String? thumbnailUrl;

  const GalleryItem({
    required this.id,
    required this.name,
    required this.path,
    required this.size,
    required this.type,
    required this.date,
    required this.createDate,
    required this.sourceEnabled,
    this.thumbnailUrl,
  });

  factory GalleryItem.fromJson(Map<String, dynamic> json) {
    return GalleryItem(
      id: json['id'].toString(),
      name: json['name'] as String? ?? '',
      path: json['path'] as String? ?? '',
      size: json['size'] as int? ?? 0,
      type: json['type'] as String? ?? 'file',
      date: json['date']?.toString() ?? DateTime.now().toIso8601String(),
      createDate: json['create_date']?.toString() ?? DateTime.now().toIso8601String(),
      sourceEnabled: json['source_enabled'] as bool? ?? false,
      thumbnailUrl: json['thumbnail_url'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'path': path,
      'size': size,
      'type': type,
      'date': date,
      'create_date': createDate,
      'source_enabled': sourceEnabled,
      'thumbnail_url': thumbnailUrl,
    };
  }

  GalleryItem copyWith({
    String? id,
    String? name,
    String? path,
    int? size,
    String? type,
    String? date,
    String? createDate,
    bool? sourceEnabled,
    String? thumbnailUrl,
  }) {
    return GalleryItem(
      id: id ?? this.id,
      name: name ?? this.name,
      path: path ?? this.path,
      size: size ?? this.size,
      type: type ?? this.type,
      date: date ?? this.date,
      createDate: createDate ?? this.createDate,
      sourceEnabled: sourceEnabled ?? this.sourceEnabled,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
    );
  }

  bool get isImage => type == 'image' || _isImageExtension(name);
  bool get isVideo => type == 'video' || _isVideoExtension(name);

  static bool _isImageExtension(String name) {
    final ext = name.split('.').last.toLowerCase();
    return ['jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp', 'heic', 'heif'].contains(ext);
  }

  static bool _isVideoExtension(String name) {
    final ext = name.split('.').last.toLowerCase();
    return ['mp4', 'avi', 'mkv', 'mov', 'wmv', 'flv', 'webm', 'm4v', 'ts', 'mpg', 'mpeg', '3gp'].contains(ext);
  }

  String get formattedSize {
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)} KB';
    if (size < 1024 * 1024 * 1024) {
      return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(size / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GalleryItem && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}
