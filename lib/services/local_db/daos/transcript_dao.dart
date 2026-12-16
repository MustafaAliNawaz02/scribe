import 'dart:convert';

import '../../../models/segment.dart';
import '../../../models/transcript.dart';
import 'dao_base.dart';

class TranscriptDao extends BaseDao {
  TranscriptDao(super.db);

  static const _tables = ['transcripts'];
  static const _segTables = ['segments'];

  Stream<List<Transcript>> watchAll() =>
      watchRows('SELECT * FROM transcripts ORDER BY created_at DESC', const [], _tables)
          .map((rows) => rows.map(Transcript.fromMap).toList());

  Stream<Transcript?> watchById(String id) =>
      watchRows('SELECT * FROM transcripts WHERE id = ?', [id], _tables)
          .map((rows) => rows.isEmpty ? null : Transcript.fromMap(rows.first));

  Stream<List<Transcript>> watchActive() => watchRows(
          "SELECT * FROM transcripts WHERE status NOT IN ('done','failed','cancelled') ORDER BY created_at",
          const [],
          _tables)
      .map((rows) => rows.map(Transcript.fromMap).toList());

  Future<Transcript?> getById(String id) async {
    final row = await getRow('SELECT * FROM transcripts WHERE id = ?', [id]);
    return row == null ? null : Transcript.fromMap(row);
  }

  /// Oldest queued transcript, or null. Used by the single worker.
  Future<Transcript?> nextQueued() async {
    final row = await getRow(
        "SELECT * FROM transcripts WHERE status = 'queued' ORDER BY created_at LIMIT 1");
    return row == null ? null : Transcript.fromMap(row);
  }

  Future<void> insert(Transcript t) => upsert(t);

  Future<void> upsert(Transcript t) => exec(
        'INSERT INTO transcripts (id, title, folder_id, tags, source_type, original_file_name, '
        'original_media_path, audio_path, is_video, duration_ms, file_size_bytes, language, '
        'detected_language, vocabulary_hint, status, progress, status_message, chunk_count, '
        'chunks_done, resume_at, full_text, word_count, is_favorite, created_at, updated_at) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?) '
        'ON CONFLICT(id) DO UPDATE SET title = excluded.title, folder_id = excluded.folder_id, '
        'tags = excluded.tags, source_type = excluded.source_type, '
        'original_file_name = excluded.original_file_name, is_video = excluded.is_video, '
        'duration_ms = excluded.duration_ms, file_size_bytes = excluded.file_size_bytes, '
        'language = excluded.language, detected_language = excluded.detected_language, '
        'vocabulary_hint = excluded.vocabulary_hint, status = excluded.status, '
        'full_text = excluded.full_text, word_count = excluded.word_count, '
        'is_favorite = excluded.is_favorite, updated_at = excluded.updated_at',
        [
          t.id, t.title, t.folderId, jsonEncode(t.tags), t.sourceType.name, t.originalFileName,
          t.originalMediaPath, t.audioPath, t.isVideo, t.durationMs, t.fileSizeBytes, t.language,
          t.detectedLanguage, t.vocabularyHint, t.status.name, t.progress, t.statusMessage,
          t.chunkCount, t.chunksDone, t.resumeAt, t.fullText, t.wordCount, t.isFavorite,
          t.createdAt, t.updatedAt,
        ],
        _tables,
      );

  static const _allowedColumns = {
    'title', 'folder_id', 'tags', 'original_media_path', 'audio_path', 'is_video',
    'duration_ms', 'language', 'detected_language', 'vocabulary_hint', 'status', 'progress',
    'status_message', 'chunk_count', 'chunks_done', 'resume_at', 'full_text', 'word_count',
    'is_favorite',
  };

  /// Updates the given columns (whitelisted) and bumps updated_at.
  Future<void> updateFields(String id, Map<String, Object?> fields, {int? nowMs}) {
    for (final k in fields.keys) {
      if (!_allowedColumns.contains(k)) throw ArgumentError('Unknown column $k');
    }
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final sets = [...fields.keys.map((k) => '$k = ?'), 'updated_at = ?'].join(', ');
    return exec('UPDATE transcripts SET $sets WHERE id = ?', [...fields.values, now, id], _tables);
  }

  /// Cascades to segments and attachments.
  Future<void> delete(String id) =>
      exec('DELETE FROM transcripts WHERE id = ?', [id], ['transcripts', 'segments', 'attachments']);

  // ---- segments ----

  Stream<List<Segment>> watchSegments(String transcriptId) => watchRows(
          'SELECT * FROM segments WHERE transcript_id = ? ORDER BY idx', [transcriptId], _segTables)
      .map((rows) => rows.map(Segment.fromMap).toList());

  Future<List<Segment>> segments(String transcriptId) async {
    final rows = await getRows(
        'SELECT * FROM segments WHERE transcript_id = ? ORDER BY idx', [transcriptId]);
    return rows.map(Segment.fromMap).toList();
  }

  Future<int> segmentCount(String transcriptId) async {
    final row = await getRow(
        'SELECT COUNT(*) AS c FROM segments WHERE transcript_id = ?', [transcriptId]);
    return (row?['c'] as int?) ?? 0;
  }

  Future<void> insertSegments(List<Segment> list) async {
    for (final s in list) {
      await exec(
        'INSERT INTO segments (transcript_id, idx, chunk_index, start_ms, end_ms, text, edited) '
        'VALUES (?, ?, ?, ?, ?, ?, ?)',
        [s.transcriptId, s.idx, s.chunkIndex, s.startMs, s.endMs, s.text, s.edited],
        _segTables,
      );
    }
  }

  Future<void> deleteSegmentsFromChunk(String transcriptId, int chunkIndex) => exec(
      'DELETE FROM segments WHERE transcript_id = ? AND chunk_index >= ?',
      [transcriptId, chunkIndex],
      _segTables);

  Future<void> deleteAllSegments(String transcriptId) =>
      exec('DELETE FROM segments WHERE transcript_id = ?', [transcriptId], _segTables);

  Future<void> updateSegmentText(int segmentId, String text) => exec(
      'UPDATE segments SET text = ?, edited = 1 WHERE id = ?', [text, segmentId], _segTables);

  /// Concatenated text; used to refresh full_text and word_count.
  Future<String> joinedText(String transcriptId) async {
    final rows = await getRows(
        'SELECT text FROM segments WHERE transcript_id = ? ORDER BY idx', [transcriptId]);
    return rows.map((r) => (r['text']! as String).trim()).join(' ');
  }
}
