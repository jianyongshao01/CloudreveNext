import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../utils/file_size_formatter.dart';

/// A widget that displays storage usage as a progress bar with text.
class StorageQuotaBar extends StatelessWidget {
  final int usedBytes;
  final int totalBytes;

  const StorageQuotaBar({
    super.key,
    required this.usedBytes,
    required this.totalBytes,
  });

  @override
  Widget build(BuildContext context) {
    final progress = totalBytes > 0 ? (usedBytes / totalBytes).clamp(0.0, 1.0) : 0.0;
    final usedStr = FileSizeFormatter.format(usedBytes);
    final totalStr = FileSizeFormatter.format(totalBytes);
    final percentage = (progress * 100).toStringAsFixed(1);

    final isWarning = progress > 0.8;
    final isCritical = progress > 0.95;

    Color progressColor;
    if (isCritical) {
      progressColor = AppColors.errorColor;
    } else if (isWarning) {
      progressColor = AppColors.folderColor;
    } else {
      progressColor = AppColors.primaryColor;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '存储空间',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(
              '$percentage%',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: progressColor,
                    fontWeight: FontWeight.w500,
                  ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 8,
            backgroundColor: Colors.grey.shade200,
            valueColor: AlwaysStoppedAnimation<Color>(progressColor),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '$usedStr / $totalStr',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}
