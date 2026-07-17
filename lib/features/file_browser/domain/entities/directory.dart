import 'file_item.dart';

class DirectoryEntity {
  final List<FileItem> objects;
  final String policyId;

  const DirectoryEntity({
    required this.objects,
    required this.policyId,
  });

  DirectoryEntity copyWith({
    List<FileItem>? objects,
    String? policyId,
  }) {
    return DirectoryEntity(
      objects: objects ?? this.objects,
      policyId: policyId ?? this.policyId,
    );
  }
}
