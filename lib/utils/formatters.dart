/// hh:mm:ss (or mm:ss under an hour) for a millisecond position.
String formatTimestamp(int ms) {
  final d = Duration(milliseconds: ms);
  String two(int n) => n.toString().padLeft(2, '0');
  final h = d.inHours;
  return h > 0
      ? '${two(h)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}'
      : '${two(d.inMinutes)}:${two(d.inSeconds % 60)}';
}

/// "1h 05m", "12m 30s" style duration for lists.
String formatDuration(int? ms) {
  if (ms == null) return '--';
  final d = Duration(milliseconds: ms);
  if (d.inHours > 0) return '${d.inHours}h ${(d.inMinutes % 60).toString().padLeft(2, '0')}m';
  if (d.inMinutes > 0) return '${d.inMinutes}m ${(d.inSeconds % 60).toString().padLeft(2, '0')}s';
  return '${d.inSeconds}s';
}
