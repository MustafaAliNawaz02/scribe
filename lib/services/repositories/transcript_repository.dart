import 'dart:convert';
import 'dart:io';

import 'package:uuid/uuid.dart';

import '../../models/app_exception.dart';
import '../../models/segment.dart';
import '../../models/transcript.dart';
import '../../utils/validators.dart';
import '../local_db/daos/attachment_dao.dart';
import '../local_db/daos/outbox_dao.dart';
import '../local_db/daos/transcript_dao.dart';
import '../local_db/database.dart';

class TranscriptRepository {
  TranscriptRepository(this._db, this._dao, this._attachments, this._outbox);
  final AppDatabase _db;
  final TranscriptDao _dao;
  final AttachmentDao _attachments;
  final OutboxDao _outbox;
  static const _uuid = Uuid();

  Stream<List<Transcript>> watchAll() => _dao.watchAll();
  Stream<List<Transcript>> watchActive() => _dao.watchActive();
  Stream<Transcript?> watchById(String id) => _dao.watchById(id);
  Stream<List<Segment>> watchSegments(String id) => _dao.watchSegments(id);
  Future<Transcript?> getById(String id) => _dao.getById(id);
  Future<List<Segment>> segments(String id) => _dao.segments(id);

  /// Inserts a queued transcript. Nothing is synced until it is done.
  Future<Transcript> createQueued({
    required String title,
    required SourceType sourceType,
    required String originalFileName,
    required String? originalMediaPath,
    required int fileSizeBytes,
    required bool isVideo,
    String language = 'auto',
    String? folderId,
    String? vocabularyHint,
    List<String> tags = const [],
    String? id,
  }) async {
    final error = Validators.title(title);
    if (error != null) throw ValidationException(error);
    final now = DateTime.now().millisecondsSinceEpoch;
    final t = Transcript(
      id: id ?? _uuid.v4(),
      title: title.trim(),
      folderId: folderId,
      tags: tags,
      sourceType: sourceType,
      originalFileName: originalFileName,
      originalMediaPath: originalMediaPath,
      fileSizeBytes: fileSizeBytes,
      isVideo: isVideo,
      language: language,
      vocabularyHint: vocabularyHint,
      status: TranscriptStatus.queued,
      createdAt: now,
      updatedAt: now,
    );
    await _dao.insert(t);
    return t;
  }

  Future<void> rename(String id, String title) async {
    final error = Validators.title(title);
    if (error != null) throw ValidationException(error);
    await _edit(id, {'title': title.trim()});
  }

  Future<void> setFavorite(String id, bool value) => _edit(id, {'is_favorite': value});

  Future<void> moveToFolder(String id, String? folderId) => _edit(id, {'folder_id': folderId});

  Future<void> setTags(String id, List<String> tags) async {
    if (tags.length > 10) throw const ValidationException('At most 10 tags');
    final tagRule = RegExp(r'^[\p{L}\p{N} _-]{1,24}$', unicode: true);
    for (final t in tags) {
      if (!tagRule.hasMatch(t)) throw ValidationException('Invalid tag "$t"');
    }
    if (tags.toSet().length != tags.length) throw const ValidationException('Duplicate tags');
    await _edit(id, {'tags': jsonEncode(tags)});
  }

  Future<void> editSegment(String transcriptId, int segmentId, String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || trimmed.length > 2000) {
      throw const ValidationException('Segment text must be 1-2000 characters');
    }
    await _db.transaction(() async {
      await _dao.updateSegmentText(segmentId, trimmed);
      await refreshFullText(transcriptId);
      await _enqueueIfDone(transcriptId);
    });
  }

  /// Recomputes full_text and word_count from segments.
  Future<void> refreshFullText(String transcriptId) async {
    final text = await _dao.joinedText(transcriptId);
    final words = text.trim().isEmpty ? 0 : text.trim().split(RegExp(r'\s+')).length;
    await _dao.updateFields(transcriptId, {'full_text': text, 'word_count': words});
  }

  /// "Delete original video": frees space, keeps the compressed audio.
  /// Returns the number of bytes freed.
  Future<int> deleteOriginalMedia(String id) async {
    final t = await _dao.getById(id);
    final path = t?.originalMediaPath;
    if (path == null) return 0;
    final file = File(path);
    var freed = 0;
    if (file.existsSync()) {
      freed = file.lengthSync();
      file.deleteSync();
    }
    await _dao.updateFields(id, {'original_media_path': null});
    return freed;
  }

  /// Called by the job service when a transcript reaches `done`.
  Future<void> enqueueSync(String id) =>
      _outbox.enqueue(EntityType.transcript, id, OutboxOp.upsert);

  /// Deletes locally and queues the remote delete. [mediaPaths] are removed by
  /// the caller (file system); attachment storage paths go into `extra`.
  Future<void> delete(String id) async {
    final attachments = await _attachments.forTranscript(id);
    final segmentCount = await _dao.segmentCount(id);
    final extra = jsonEncode({
      'storagePaths': attachments.map((a) => a.storagePath).toList(),
      'segmentChunks': (segmentCount / 400).ceil() + 1,
    });
    await _db.transaction(() async {
      await _dao.delete(id);
      await _outbox.enqueue(EntityType.transcript, id, OutboxOp.delete, extra: extra);
    });
  }

  Future<void> _edit(String id, Map<String, Object?> fields) => _db.transaction(() async {
        await _dao.updateFields(id, fields);
        await _enqueueIfDone(id);
      });

  Future<void> _enqueueIfDone(String id) async {
    final t = await _dao.getById(id);
    if (t != null && t.status == TranscriptStatus.done) await enqueueSync(id);
  }
}
