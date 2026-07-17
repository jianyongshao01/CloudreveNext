import '../../domain/entities/file_item.dart';

class FileItemModel extends FileItem {
  const FileItemModel({
    required super.id,
    required super.name,
    required super.path,
    required super.size,
    required super.type,
    required super.createdAt,
    required super.updatedAt,
    super.pic,
    super.sourceEnabled,
  });

  /// Parse Cloudreve v4 file object.
  /// v4 format:
  /// {
  ///   "type": 0 or 1,  (0=file, 1=folder)
  ///   "id": "...",
  ///   "name": "...",
  ///   "created_at": "ISO timestamp",
  ///   "updated_at": "ISO timestamp",
  ///   "size": 12345,
  ///   "path": "cloudreve://my/...",
  ///   "metadata": null,
  ///   "capability": "...",
  ///   "owned": true,
  ///   "primary_entity": "..."
  /// }
  factory FileItemModel.fromJson(Map<String, dynamic> json) {
    // Handle type: v4 uses int (0=file, 1=folder), v3 used string ("file"/"dir")
    int fileType;
    final typeValue = json['type'];
    if (typeValue is int) {
      fileType = typeValue;
    } else if (typeValue is String) {
      // Backward compatibility with v3 format
      fileType = typeValue == 'dir' ? 1 : 0;
    } else {
      fileType = 0;
    }

    // Handle date fields: v4 uses created_at/updated_at, v3 used date/create_date
    final updatedAt = json['updated_at']?.toString()
        ?? json['date']?.toString()
        ?? '';
    final createdAt = json['created_at']?.toString()
        ?? json['create_date']?.toString()
        ?? '';

    return FileItemModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      path: json['path']?.toString() ?? '',
      size: (json['size'] as num?)?.toInt() ?? 0,
      type: fileType,
      createdAt: createdAt,
      updatedAt: updatedAt,
      pic: json['pic']?.toString() ?? '',
      sourceEnabled: json['source_enabled'] == true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'path': path,
      'size': size,
      'type': type,
      'created_at': createdAt,
      'updated_at': updatedAt,
      'pic': pic,
      'source_enabled': sourceEnabled,
    };
  }
}
