import 'package:flutter/material.dart';
import '../utils/file_type_helper.dart';

/// A widget that displays the appropriate icon for a file based on its name or type.
class FileIcon extends StatelessWidget {
  final String? fileName;
  final FileType? fileType;
  final double size;
  final bool isFolder;

  const FileIcon({
    super.key,
    this.fileName,
    this.fileType,
    this.size = 24,
    this.isFolder = false,
  }) : assert(fileName != null || fileType != null,
            'Either fileName or fileType must be provided');

  @override
  Widget build(BuildContext context) {
    final type = isFolder
        ? FileType.folder
        : fileType ?? FileTypeHelper.getFileType(fileName!);
    final icon = FileTypeHelper.getFileIcon(type);
    final color = FileTypeHelper.getFileColor(type);

    return Icon(icon, size: size, color: color);
  }
}
