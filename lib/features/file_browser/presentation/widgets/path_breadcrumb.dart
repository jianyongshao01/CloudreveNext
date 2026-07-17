import 'package:flutter/material.dart';

class PathBreadcrumb extends StatelessWidget {
  final String path; // Can be traditional path or cloudreve:// URI
  final ValueChanged<String> onPathTap;

  const PathBreadcrumb({
    super.key,
    required this.path,
    required this.onPathTap,
  });

  List<_PathSegment> get _segments {
    final segments = <_PathSegment>[];

    // Handle cloudreve:// URIs
    String workingPath = path;
    String rootUri = 'cloudreve://my/';
    if (workingPath.startsWith('cloudreve://my/')) {
      workingPath = workingPath.substring('cloudreve://my/'.length);
    } else if (workingPath.startsWith('cloudreve://my')) {
      workingPath = '';
    } else if (workingPath.startsWith('/')) {
      workingPath = workingPath.substring(1);
      rootUri = '/';
    }

    // Root segment
    segments.add(_PathSegment(name: '全部文件', path: rootUri));

    if (workingPath.isEmpty) return segments;

    final parts = workingPath.split('/').where((s) => s.isNotEmpty).toList();
    final pathBuffer = StringBuffer(rootUri);
    if (!rootUri.endsWith('/')) pathBuffer.write('/');

    for (final part in parts) {
      pathBuffer.write('$part/');
      final segmentPath = pathBuffer.toString();
      // Decode URL-encoded characters for display
      final displayName = Uri.decodeComponent(part);
      // Remove trailing slash for display, but keep it in the path for API calls
      segments.add(_PathSegment(
        name: displayName,
        path: segmentPath.endsWith('/') && segmentPath.length > rootUri.length
            ? segmentPath.substring(0, segmentPath.length - 1)
            : segmentPath,
      ));
    }

    return segments;
  }

  @override
  Widget build(BuildContext context) {
    final segments = _segments;

    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context).dividerColor,
            width: 0.5,
          ),
        ),
      ),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        itemCount: segments.length,
        separatorBuilder: (_, __) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Icon(
            Icons.chevron_right,
            size: 18,
            color: Colors.grey.shade400,
          ),
        ),
        itemBuilder: (context, index) {
          final segment = segments[index];
          final isLast = index == segments.length - 1;

          return Center(
            child: GestureDetector(
              onTap: isLast ? null : () => onPathTap(segment.path),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isLast
                      ? Theme.of(context).colorScheme.primaryContainer
                      : Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  segment.name,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isLast ? FontWeight.bold : FontWeight.normal,
                    color: isLast
                        ? Theme.of(context).colorScheme.primary
                        : Colors.grey.shade700,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PathSegment {
  final String name;
  final String path;

  const _PathSegment({required this.name, required this.path});
}
