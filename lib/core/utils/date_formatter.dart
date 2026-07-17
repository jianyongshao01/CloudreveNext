/// Utility class for formatting dates in Chinese locale.
class DateFormatter {
  DateFormatter._();

  /// Formats an ISO 8601 date string into a display-friendly string.
  /// Returns "今天 HH:mm", "昨天 HH:mm", "M月D日", or "YYYY年M月D日".
  static String formatDateTime(String isoString) {
    final date = DateTime.parse(isoString).toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final fileDate = DateTime(date.year, date.month, date.day);
    final diff = today.difference(fileDate).inDays;

    final timeStr = '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

    if (diff == 0) {
      return '今天 $timeStr';
    } else if (diff == 1) {
      return '昨天 $timeStr';
    } else if (date.year == now.year) {
      return '${date.month}月${date.day}日';
    } else {
      return '${date.year}年${date.month}月${date.day}日';
    }
  }

  /// Formats a [DateTime] into a date label for timeline grouping.
  /// Returns "今天", "昨天", or "X月X日".
  static String formatDateLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final fileDate = DateTime(date.year, date.month, date.day);
    final diff = today.difference(fileDate).inDays;

    if (diff == 0) {
      return '今天';
    } else if (diff == 1) {
      return '昨天';
    } else if (date.year == now.year) {
      return '${date.month}月${date.day}日';
    } else {
      return '${date.year}年${date.month}月${date.day}日';
    }
  }

  /// Formats an ISO 8601 date string into relative time.
  /// Returns "刚刚", "X分钟前", "X小时前", "昨天", "X天前", or "YYYY年M月D日".
  static String formatRelativeTime(String isoString) {
    final date = DateTime.parse(isoString).toLocal();
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inSeconds < 60) {
      return '刚刚';
    } else if (diff.inMinutes < 60) {
      return '${diff.inMinutes}分钟前';
    } else if (diff.inHours < 24) {
      return '${diff.inHours}小时前';
    } else if (diff.inDays == 1) {
      return '昨天';
    } else if (diff.inDays < 30) {
      return '${diff.inDays}天前';
    } else if (date.year == now.year) {
      return '${date.month}月${date.day}日';
    } else {
      return '${date.year}年${date.month}月${date.day}日';
    }
  }
}
