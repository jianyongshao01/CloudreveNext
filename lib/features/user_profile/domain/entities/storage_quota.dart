class StorageQuota {
  final int used;
  final int total;

  const StorageQuota({required this.used, required this.total});

  double get percentage => total > 0 ? used / total : 0;

  String get formattedUsed => _formatBytes(used);
  String get formattedTotal => _formatBytes(total);
  String get formattedRemaining => _formatBytes(total - used);

  static String _formatBytes(int bytes) {
    if (bytes < 0) return '0 B';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  factory StorageQuota.fromJson(Map<String, dynamic> json) {
    return StorageQuota(
      used: json['used'] as int? ?? 0,
      total: json['total'] as int? ?? 0,
    );
  }
}
