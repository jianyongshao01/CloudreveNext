import 'gallery_item.dart';

class TimelineGroup {
  final DateTime date;
  final String label;
  final List<GalleryItem> items;

  const TimelineGroup({
    required this.date,
    required this.label,
    required this.items,
  });
}

class TimelineGrouper {
  static List<TimelineGroup> groupByDate(List<GalleryItem> items) {
    final now = DateTime.now();
    final groups = <DateTime, List<GalleryItem>>{};

    for (final item in items) {
      final date = DateTime.parse(item.date);
      final day = DateTime(date.year, date.month, date.day);
      groups.putIfAbsent(day, () => []).add(item);
    }

    final sortedEntries = groups.entries.toList()
      ..sort((a, b) => b.key.compareTo(a.key));
    return sortedEntries.map((entry) => TimelineGroup(
          date: entry.key,
          label: _getDateLabel(entry.key, now),
          items: entry.value,
        )).toList();
  }

  static List<TimelineGroup> groupByMonth(List<GalleryItem> items) {
    final groups = <DateTime, List<GalleryItem>>{};

    for (final item in items) {
      final date = DateTime.parse(item.date);
      final month = DateTime(date.year, date.month, 1);
      groups.putIfAbsent(month, () => []).add(item);
    }

    final sortedEntries = groups.entries.toList()
      ..sort((a, b) => b.key.compareTo(a.key));
    return sortedEntries.map((entry) => TimelineGroup(
          date: entry.key,
          label: '${entry.key.year}年${entry.key.month}月',
          items: entry.value,
        )).toList();
  }

  static String _getDateLabel(DateTime date, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final target = DateTime(date.year, date.month, date.day);

    if (target == today) return '今天';
    if (target == yesterday) return '昨天';
    return '${date.year}年${date.month}月${date.day}日';
  }
}
