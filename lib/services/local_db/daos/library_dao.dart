import '../../../models/enums.dart';
import '../../../models/library_query.dart';
import '../../../models/search_result.dart';
import '../../../models/transcript.dart';
import '../../../utils/fts_query.dart';
import 'dao_base.dart';

/// Filtered/sorted transcript lists and full-text search.
class LibraryDao extends BaseDao {
  LibraryDao(super.db);

  static const _maxHitsPerTranscript = 3;
  static const _activeStatuses = "'queued','preparing','transcribing','waitingForNetwork','rateLimited'";

  /// WHERE clauses (without the keyword) and their args, using alias `t`.
  static ({List<String> clauses, List<Object?> args}) buildFilters(LibraryQuery q) {
    final clauses = <String>[];
    final args = <Object?>[];
    if (q.folderIds.isNotEmpty || q.includeNoFolder) {
      final parts = <String>[];
      if (q.folderIds.isNotEmpty) {
        parts.add('t.folder_id IN (${_marks(q.folderIds.length)})');
        args.addAll(q.folderIds);
      }
      if (q.includeNoFolder) parts.add('t.folder_id IS NULL');
      clauses.add('(${parts.join(' OR ')})');
    }
    if (q.tags.isNotEmpty) {
      clauses.add('EXISTS (SELECT 1 FROM json_each(t.tags) WHERE value IN (${_marks(q.tags.length)}))');
      args.addAll(q.tags);
    }
    if (q.types.isNotEmpty) {
      clauses.add('t.source_type IN (${_marks(q.types.length)})');
      args.addAll(q.types.map((e) => e.name));
    }
    if (q.statuses.isNotEmpty) {
      final parts = <String>[];
      for (final s in q.statuses) {
        parts.add(switch (s) {
          StatusGroup.done => "t.status = 'done'",
          StatusGroup.inProgress => 't.status IN ($_activeStatuses)',
          StatusGroup.failed => "t.status IN ('failed','cancelled')",
        });
      }
      clauses.add('(${parts.join(' OR ')})');
    }
    if (q.favoritesOnly) clauses.add('t.is_favorite = 1');
    if (q.range != null) {
      clauses.add('t.created_at BETWEEN ? AND ?');
      args
        ..add(q.range!.start.millisecondsSinceEpoch)
        ..add(q.range!.end.millisecondsSinceEpoch);
    }
    return (clauses: clauses, args: args);
  }

  static String _marks(int n) => List.filled(n, '?').join(',');

  static String orderBy(SortOption s) => switch (s) {
        SortOption.newest => 't.created_at DESC',
        SortOption.oldest => 't.created_at ASC',
        SortOption.titleAsc => 't.title COLLATE NOCASE ASC',
        SortOption.titleDesc => 't.title COLLATE NOCASE DESC',
        SortOption.longest => 'COALESCE(t.duration_ms, 0) DESC',
        SortOption.shortest => 'COALESCE(t.duration_ms, 0) ASC',
      };

  /// Filtered + sorted list (no text search).
  Stream<List<Transcript>> watch(LibraryQuery q) {
    final f = buildFilters(q);
    final where = f.clauses.isEmpty ? '' : 'WHERE ${f.clauses.join(' AND ')}';
    return watchRows('SELECT t.* FROM transcripts t $where ORDER BY ${orderBy(q.sort)}', f.args,
            ['transcripts'])
        .map((rows) => rows.map(Transcript.fromMap).toList());
  }

  /// Text search combined with the filters; grouped per transcript, title
  /// matches first, then best rank; up to 3 lines each.
  Stream<List<SearchResult>> watchSearch(LibraryQuery q) {
    final fts = buildFtsQuery(q.text);
    final f = buildFilters(q);
    final extra = f.clauses.isEmpty ? '' : 'AND ${f.clauses.join(' AND ')}';
    final like = '%${q.text.trim().replaceAll('%', r'\%').replaceAll('_', r'\_')}%';

    // Re-run whenever transcripts or segments change.
    return watchRows(
      "SELECT t.* FROM transcripts t WHERE t.title LIKE ? ESCAPE '\\' $extra ORDER BY ${orderBy(q.sort)}",
      [like, ...f.args],
      ['transcripts', 'segments'],
    ).asyncMap((titleRows) async {
      final byId = <String, SearchResult>{};
      final order = <String>[];
      for (final r in titleRows) {
        final t = Transcript.fromMap(r);
        byId[t.id] = SearchResult(transcript: t, titleMatch: true, hits: const []);
        order.add(t.id);
      }
      if (fts != null) {
        final rows = await getRows(
          'SELECT t.*, s.id AS seg_id, s.start_ms AS seg_start, '
          "highlight(segments_fts, 0, '[[', ']]') AS hl, bm25(segments_fts) AS rank "
          'FROM segments_fts JOIN segments s ON s.id = segments_fts.rowid '
          'JOIN transcripts t ON t.id = s.transcript_id '
          'WHERE segments_fts MATCH ? $extra ORDER BY rank',
          [fts, ...f.args],
        );
        for (final r in rows) {
          final id = r['id']! as String;
          final hit = SearchHit(
            segmentId: r['seg_id']! as int,
            startMs: r['seg_start']! as int,
            highlighted: r['hl']! as String,
          );
          final existing = byId[id];
          if (existing == null) {
            byId[id] = SearchResult(transcript: Transcript.fromMap(r), titleMatch: false, hits: [hit]);
            order.add(id);
          } else if (existing.hits.length < _maxHitsPerTranscript) {
            byId[id] = SearchResult(
                transcript: existing.transcript,
                titleMatch: existing.titleMatch,
                hits: [...existing.hits, hit]);
          }
        }
      }
      // Title matches first (already first in `order`), content-only after.
      return [for (final id in order) byId[id]!];
    });
  }

  /// Distinct tags across all transcripts (for the Tags filter).
  Stream<List<String>> watchAllTags() => watchRows(
          'SELECT DISTINCT value AS tag FROM transcripts, json_each(transcripts.tags) ORDER BY value COLLATE NOCASE',
          const [],
          ['transcripts'])
      .map((rows) => rows.map((r) => r['tag']! as String).toList());
}
