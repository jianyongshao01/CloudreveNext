import '../../domain/entities/directory.dart';
import '../../domain/entities/file_item.dart';
import 'file_item_model.dart';

class DirectoryResponseModel extends DirectoryEntity {
  const DirectoryResponseModel({
    required super.objects,
    required super.policyId,
    this.nextToken = '',
  });

  /// Cursor-based pagination token for v4 API
  final String nextToken;

  /// Parse Cloudreve v4 file listing response.
  /// v4 format:
  /// {
  ///   "code": 0,
  ///   "data": {
  ///     "files": [...],         ← v4 uses "files" (NOT "objects")
  ///     "parent": {...},
  ///     "pagination": {
  ///       "page": 0,
  ///       "page_size": 100,
  ///       "is_cursor": true/false,
  ///       "next_token": "..."
  ///     },
  ///     "storage_policy": {...}
  ///   }
  /// }
  factory DirectoryResponseModel.fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>? ?? json;

    // v4 uses "files", v3 uses "objects" — try both
    final filesList = (data['files'] as List<dynamic>?)
            ?? (data['objects'] as List<dynamic>?)
            ?? [];
    final objects = filesList
        .map((e) => FileItemModel.fromJson(e as Map<String, dynamic>))
        .cast<FileItem>()
        .toList();

    // Storage policy
    final policy = (data['storage_policy'] ?? data['policy']) as Map<String, dynamic>?;
    final policyId = policy?['id']?.toString() ?? '';

    // Pagination token (v4 cursor-based)
    final pagination = data['pagination'] as Map<String, dynamic>?;
    final nextToken = pagination?['next_token']?.toString() ?? '';

    return DirectoryResponseModel(
      objects: objects,
      policyId: policyId,
      nextToken: nextToken,
    );
  }
}
