import 'dao_base.dart';

class StatsTotals {
  const StatsTotals({required this.count, required this.durationMs, required this.words});
  final int count;
  final int durationMs;
  final int words;
  double get hours => durationMs / 3600000.0;
  double get averageMinutes => count == 0 ? 0 : durationMs / count / 60000.0;
}

/// Aggregates for the Insights screen (done transcripts only).
class StatsDao extends BaseDao {
  StatsDao(super.db);

  static const _t = ['transcripts'];

  Stream<StatsTotals> watchTotals() => watchRows(
          "SELECT COUNT(*) AS c, COALESCE(SUM(duration_ms), 0) AS d, COALESCE(SUM(word_count), 0) AS w "
          "FROM transcripts WHERE status = 'done'",
          const [],
          _t)
      .map((rows) => StatsTotals(
            count: rows.first['c']! as int,
            durationMs: (rows.first['d']! as num).toInt(),
            words: (rows.first['w']! as num).toInt(),
          ));

  /// Minutes transcribed per local day for the last [days] days.
  Stream<List<({String day, double minutes})>> watchMinutesPerDay(int days) {
    final since = DateTime.now().subtract(Duration(days: days)).millisecondsSinceEpoch;
    return watchRows(
            "SELECT date(created_at / 1000, 'unixepoch', 'localtime') AS day, "
            'SUM(COALESCE(duration_ms, 0)) / 60000.0 AS minutes FROM transcripts '
            "WHERE status = 'done' AND created_at >= ? GROUP BY day ORDER BY day",
            [since],
            _t)
        .map((rows) => [
              for (final r in rows) (day: r['day']! as String, minutes: (r['minutes']! as num).toDouble()),
            ]);
  }

  /// Minutes per folder ("No folder" for unfiled transcripts).
  Stream<List<({String folder, double minutes})>> watchMinutesPerFolder() => watchRows(
          "SELECT COALESCE(f.name, 'No folder') AS folder, "
          'SUM(COALESCE(t.duration_ms, 0)) / 60000.0 AS minutes FROM transcripts t '
          "LEFT JOIN folders f ON f.id = t.folder_id WHERE t.status = 'done' GROUP BY folder",
          const [],
          ['transcripts', 'folders'])
      .map((rows) => [
            for (final r in rows)
              (folder: r['folder']! as String, minutes: (r['minutes']! as num).toDouble()),
          ]);

  /// Cumulative word count by day.
  Stream<List<({String day, int words})>> watchCumulativeWords() => watchRows(
          "SELECT date(created_at / 1000, 'unixepoch', 'localtime') AS day, "
          "SUM(word_count) AS words FROM transcripts WHERE status = 'done' GROUP BY day ORDER BY day",
          const [],
          _t)
      .map((rows) {
        var running = 0;
        return [
          for (final r in rows)
            (day: r['day']! as String, words: running += (r['words']! as num).toInt()),
        ];
      });
}
