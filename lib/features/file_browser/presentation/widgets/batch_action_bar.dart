import 'package:flutter/material.dart';

class BatchActionBar extends StatelessWidget {
  final int selectedCount;
  final bool isAllSelected;
  final VoidCallback? onDelete;
  final VoidCallback? onDownload;
  final VoidCallback? onShare;
  final VoidCallback? onSelectAll;

  const BatchActionBar({
    super.key,
    required this.selectedCount,
    this.isAllSelected = false,
    this.onDelete,
    this.onDownload,
    this.onShare,
    this.onSelectAll,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildActionButton(
                context,
                icon: isAllSelected ? Icons.deselect : Icons.select_all,
                label: isAllSelected ? '取消全选' : '全选',
                onTap: onSelectAll,
              ),
              _buildActionButton(
                context,
                icon: Icons.download,
                label: '下载',
                onTap: onDownload,
              ),
              _buildActionButton(
                context,
                icon: Icons.share,
                label: '分享',
                onTap: onShare,
              ),
              _buildActionButton(
                context,
                icon: Icons.delete_outline,
                label: '删除',
                onTap: onDelete,
                color: Colors.red,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionButton(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
    Color? color,
  }) {
    final actionColor = color ?? Theme.of(context).colorScheme.onSurface;
    final isEnabled = onTap != null && selectedCount > 0;

    return Expanded(
      child: InkWell(
        onTap: isEnabled ? onTap : null,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                color: isEnabled ? actionColor : actionColor.withOpacity(0.3),
                size: 24,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: isEnabled ? actionColor : actionColor.withOpacity(0.3),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
