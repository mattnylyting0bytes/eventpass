String _two(int n) => n.toString().padLeft(2, '0');

/// Formats [date] as `YYYY-MM-DD HH:mm` in its current timezone.
String formatDateTime(DateTime date) =>
    '${date.year}-${_two(date.month)}-${_two(date.day)} '
    '${_two(date.hour)}:${_two(date.minute)}';

/// Formats [date] as `YYYY-MM-DD HH:mm:ss` in its current timezone.
String formatDateTimeWithSeconds(DateTime date) =>
    '${formatDateTime(date)}:${_two(date.second)}';

/// Formats [date] as `MMM d, h:mm a` style short label for cards.
String formatTimeOnly(DateTime date) {
  final hour12 = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final period = date.hour >= 12 ? 'PM' : 'AM';
  return '$hour12:${_two(date.minute)} $period';
}
