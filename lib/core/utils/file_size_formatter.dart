/// Utility class for formatting file sizes into human-readable strings.
class FileSizeFormatter {
  FileSizeFormatter._();

  static const List<String> _units = ['B', 'KB', 'MB', 'GB', 'TB'];

  /// Formats [bytes] into a human-readable string (e.g., "1.5 GB").
  static String format(int bytes) {
    if (bytes < 0) return '0 B';
    if (bytes == 0) return '0 B';

    double size = bytes.toDouble();
    int unitIndex = 0;

    while (size >= 1024 && unitIndex < _units.length - 1) {
      size /= 1024;
      unitIndex++;
    }

    if (unitIndex == 0) {
      return '$bytes B';
    }

    return '${size.toStringAsFixed(1)} ${_units[unitIndex]}';
  }
}
