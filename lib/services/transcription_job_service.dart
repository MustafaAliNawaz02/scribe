import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../models/app_exception.dart';
import '../models/groq_models.dart';
import '../models/segment.dart';
import '../models/transcript.dart';
import '../utils/constants.dart';
import '../utils/error_mapper.dart';
import '../utils/hallucination_filter.dart';
import '../utils/logger.dart';
import 'connectivity_service.dart';
import 'foreground_service_controller.dart';
import 'groq_service.dart';
import 'local_db/daos/transcript_dao.dart';
import 'local_db/database.dart';
import 'media_processing_service.dart';
import 'notification_service.dart';
import 'repositories/transcript_repository.dart';
import 'settings_service.dart';

/// Queue + pipeline: probe -> compress -> split -> transcribe chunk by chunk.
/// One worker, FIFO. Progress is saved per chunk so a killed app resumes.
class TranscriptionJobService {
  TranscriptionJobService({
    required this.uid,
    required this.db,
    required this.dao,
    required this.repo,
    required this.media,
    required this.groq,
    required this.connectivity,
    required this.notifications,
    required this.foreground,
    required this.settings,
    required this.docsDir,
    required this.cacheDir,
  });

  static const _tag = 'JobService';
  static const _uuid = Uuid();

  final String uid;
  final AppDatabase db;
  final TranscriptDao dao;
  final TranscriptRepository repo;
  final MediaProcessingService media;
  final GroqService groq;
  final ConnectivityService connectivity;
  final NotificationService notifications;
  final ForegroundServiceController foreground;
  final SettingsService settings;
  final Future<Directory> Function() docsDir;
  final Future<Directory> Function() cacheDir;

  bool _started = false;
  bool _working = false;
  String? _currentId;
  Completer<void>? _cancelSignal;
  final _cancelled = <String>{};
  final _lastProgress = <String, double>{};

  // ------------------------------------------------------------ lifecycle

  /// Resets interrupted jobs to `queued` and starts working.
  Future<void> start() async {
    _started = true;
    await dao.exec(
      "UPDATE transcripts SET status = 'queued' WHERE status IN "
      "('preparing','transcribing','waitingForNetwork','rateLimited')",
      const [],
      ['transcripts'],
    );
    _wake();
  }

  Future<void> stop() async {
    _started = false;
    groq.cancel();
    await media.cancel();
    await foreground.stop();
  }

  void _wake() {
    if (_working || !_started) return;
    unawaited(_drain());
  }

  Future<void> _drain() async {
    _working = true;
    try {
      while (_started) {
        final next = await dao.nextQueued();
        if (next == null) break;
        await _runJob(next);
      }
    } finally {
      _working = false;
      await foreground.stop();
    }
    // A job may have been queued while we were shutting down.
    if (_started && await dao.nextQueued() != null) _wake();
  }

  // --------------------------------------------------------------- public

  Future<Directory> _mediaDir(String id) async {
    final docs = await docsDir();
    return Directory(p.join(docs.path, 'users', uid, 'media', id));
  }

  Future<Directory> _chunkDir(String id) async {
    final cache = await cacheDir();
    return Directory(p.join(cache.path, 'chunks', id));
  }

  /// Copies the picked file into app storage and queues a transcription.
  Future<Transcript> createJob({
    required String sourcePath,
    required String originalFileName,
    required String title,
    required SourceType sourceType,
    String language = 'auto',
    String? folderId,
    String? vocabularyHint,
    List<String> tags = const [],
    void Function(double progress)? onImportProgress,
  }) async {
    final id = _uuid.v4();
    final dir = await _mediaDir(id);
    await dir.create(recursive: true);
    final source = File(sourcePath);
    final destination = File(p.join(dir.path, 'original${p.extension(originalFileName)}'));
    try {
      final total = await source.length();
      var copied = 0;
      final sink = destination.openWrite();
      await for (final chunk in source.openRead()) {
        sink.add(chunk);
        copied += chunk.length;
        if (total > 0) onImportProgress?.call(copied / total);
      }
      await sink.close();
    } on FileSystemException catch (e) {
      await dir.delete(recursive: true);
      if (e.osError?.errorCode == _enospc) throw const StorageFullException();
      rethrow;
    }
    final t = await repo.createQueued(
      id: id,
      title: title,
      sourceType: sourceType,
      originalFileName: originalFileName,
      originalMediaPath: destination.path,
      fileSizeBytes: await destination.length(),
      isVideo: sourceType == SourceType.videoFile,
      language: language,
      folderId: folderId,
      vocabularyHint: vocabularyHint,
      tags: tags,
    );
    _wake();
    return t;
  }

  /// Cancels a running or queued job.
  Future<void> cancel(String id) async {
    if (_currentId == id) {
      _cancelled.add(id);
      _cancelSignal?.complete();
      groq.cancel();
      await media.cancel();
    } else {
      await dao.updateFields(id, {'status': TranscriptStatus.cancelled.name, 'status_message': 'Cancelled'});
    }
  }

  /// Retry after failed/cancelled: resumes from the last completed chunk.
  Future<void> retry(String id) async {
    await dao.updateFields(id, {'status': TranscriptStatus.queued.name, 'status_message': null});
    _wake();
  }

  /// Deletes the transcript, its media files and queues the cloud delete.
  Future<void> deleteTranscript(String id) async {
    if (_currentId == id) await cancel(id);
    final dir = await _mediaDir(id);
    final chunks = await _chunkDir(id);
    await repo.delete(id);
    for (final d in [dir, chunks]) {
      if (d.existsSync()) d.deleteSync(recursive: true);
    }
  }

  // ------------------------------------------------------------- pipeline

  Future<void> _runJob(Transcript t) async {
    final id = t.id;
    _currentId = id;
    _cancelled.remove(id);
    _cancelSignal = Completer<void>();
    _lastProgress.remove(id);
    await foreground.show('Preparing ${t.title}');
    try {
      final chunks = await _prepare(t);
      await _transcribe(id, chunks);
      await _finish(id);
    } catch (e, st) {
      if (!_started) {
        // Stopped by logout/dispose, not by the user: leave it resumable.
        await _requeueAfterStop(id);
      } else if (e is CancelledException) {
        await dao.updateFields(id, {'status': TranscriptStatus.cancelled.name, 'status_message': 'Cancelled'});
      } else {
        Log.e(_tag, 'Job $id failed', e, st);
        await _fail(id, t.title, e);
      }
    } finally {
      _currentId = null;
      _cancelSignal = null;
      _cancelled.remove(id);
    }
  }

  /// The database may already be closed during logout; start() also resets
  /// interrupted rows, so a failed write here is harmless.
  Future<void> _requeueAfterStop(String id) async {
    try {
      await dao.updateFields(id, {'status': TranscriptStatus.queued.name, 'status_message': null});
    } catch (e) {
      Log.d(_tag, 'Could not requeue $id after stop: $e');
    }
  }

  void _checkCancelled(String id) {
    if (_cancelled.contains(id)) throw const CancelledException();
  }

  /// Races [work] against the cancel signal so waits are cancellable.
  Future<void> _cancellable(String id, Future<void> work) async {
    final signal = _cancelSignal;
    await Future.any([work, if (signal != null) signal.future]);
    _checkCancelled(id);
  }

  Future<List<AudioChunk>> _prepare(Transcript t) async {
    final id = t.id;
    await dao.updateFields(id, {
      'status': TranscriptStatus.preparing.name,
      'status_message': 'Preparing audio…',
      'progress': 0.0,
    });
    var audio = t.audioPath == null ? null : File(t.audioPath!);
    var durationMs = t.durationMs;

    if (audio == null || !audio.existsSync()) {
      final sourcePath = t.originalMediaPath;
      if (sourcePath == null || !File(sourcePath).existsSync()) {
        throw const MediaProcessingException('The original file is no longer on this device');
      }
      final info = await media.probe(sourcePath);
      _checkCancelled(id);
      durationMs = info.durationMs;
      final dir = await _mediaDir(id);
      await dir.create(recursive: true);
      audio = File(p.join(dir.path, 'audio.ogg'));
      await dao.updateFields(id, {'duration_ms': durationMs, 'is_video': info.hasVideo});
      await media.compress(
        sourcePath,
        audio.path,
        durationMs: durationMs,
        onProgress: (f) => _progress(id, t.title, f * JobConstants.prepareProgressShare),
      );
      _checkCancelled(id);
      await dao.updateFields(id, {'audio_path': audio.path});
    } else if (durationMs == null) {
      durationMs = (await media.probe(audio.path)).durationMs;
      await dao.updateFields(id, {'duration_ms': durationMs});
    }

    final chunks = await media.split(audio, await _chunkDir(id), durationMs: durationMs);
    _checkCancelled(id);
    await dao.updateFields(id, {'chunk_count': chunks.length});
    return chunks;
  }

  Future<void> _transcribe(String id, List<AudioChunk> chunks) async {
    final t = (await dao.getById(id))!;
    // Throw away output of a chunk that was interrupted mid-way.
    await dao.deleteSegmentsFromChunk(id, t.chunksDone);
    var nextIdx = await dao.segmentCount(id);
    var previousTail = await _tailText(id);
    final language = t.language == 'auto' ? null : t.language;

    for (var i = t.chunksDone; i < chunks.length; i++) {
      _checkCancelled(id);
      await dao.updateFields(id, {
        'status': TranscriptStatus.transcribing.name,
        'status_message': 'Transcribing part ${i + 1} of ${chunks.length}',
      });
      final prompt = [t.vocabularyHint, previousTail]
          .where((s) => s != null && s.trim().isNotEmpty)
          .join(' ');
      final result = await _transcribeChunk(id, chunks[i], language: language, prompt: prompt);

      final rows = <Segment>[];
      for (final s in result.segments) {
        rows.add(Segment(
          transcriptId: id,
          idx: nextIdx++,
          chunkIndex: i,
          startMs: chunks[i].offsetMs + (s.start * 1000).round(),
          endMs: chunks[i].offsetMs + (s.end * 1000).round(),
          text: s.text.trim(),
        ));
      }
      final progress = JobConstants.prepareProgressShare +
          (1 - JobConstants.prepareProgressShare) * (i + 1) / chunks.length;
      await db.transaction(() async {
        await dao.insertSegments(rows);
        await dao.updateFields(id, {
          'chunks_done': i + 1,
          'progress': progress,
          if (i == 0) 'detected_language': result.language,
        });
      });
      _progress(id, t.title, progress, persist: false);
      if (rows.isNotEmpty) {
        final text = rows.map((s) => s.text).join(' ');
        previousTail = text.length > GroqConstants.contextTailChars
            ? text.substring(text.length - GroqConstants.contextTailChars)
            : text;
      }
    }
  }

  /// One chunk through Groq with the plan's retry rules (offline wait, 429
  /// wait, 413 re-split). 5xx/timeouts are retried inside GroqService.
  Future<GroqTranscription> _transcribeChunk(
    String id,
    AudioChunk chunk, {
    String? language,
    required String prompt,
    bool allowResplit = true,
  }) async {
    while (true) {
      _checkCancelled(id);
      try {
        if (!await connectivity.isOnline) await _waitForNetwork(id);
        final r = await groq.transcribe(chunk.file, language: language, prompt: prompt);
        return GroqTranscription(
          text: r.text,
          language: r.language,
          duration: r.duration,
          segments: filterHallucinations(r.segments),
          requestId: r.requestId,
        );
      } on NoInternetException {
        _checkCancelled(id);
        await _waitForNetwork(id);
      } on RateLimitedException catch (e) {
        await _waitForRateLimit(id, e.retryAfter);
      } on PayloadTooLargeException {
        if (!allowResplit) rethrow;
        return _transcribeInHalves(id, chunk, language: language, prompt: prompt);
      }
    }
  }

  /// 413 fallback: re-split the chunk into 300 s pieces and transcribe those.
  Future<GroqTranscription> _transcribeInHalves(
    String id,
    AudioChunk chunk, {
    String? language,
    required String prompt,
  }) async {
    final info = await media.probe(chunk.file.path);
    final subDir = Directory('${chunk.file.path}_sub');
    final parts = await media.split(chunk.file, subDir,
        durationMs: info.durationMs, chunkSeconds: MediaConstants.fallbackChunkSeconds, force: true);
    final all = <GroqSegment>[];
    var detected = '';
    for (final part in parts) {
      final r = await _transcribeChunk(id, part,
          language: language, prompt: prompt, allowResplit: false);
      detected = detected.isEmpty ? r.language : detected;
      final shift = part.offsetMs / 1000.0;
      for (final s in r.segments) {
        all.add(GroqSegment(
          id: s.id,
          start: s.start + shift,
          end: s.end + shift,
          text: s.text,
          avgLogprob: s.avgLogprob,
          noSpeechProb: s.noSpeechProb,
        ));
      }
    }
    return GroqTranscription(
        text: all.map((s) => s.text).join(' '),
        language: detected,
        duration: info.durationMs / 1000.0,
        segments: all);
  }

  Future<void> _waitForNetwork(String id) async {
    await dao.updateFields(id, {
      'status': TranscriptStatus.waitingForNetwork.name,
      'status_message': 'Waiting for network…',
    });
    await _cancellable(id, connectivity.waitUntilOnline());
    await dao.updateFields(id, {'status': TranscriptStatus.transcribing.name});
  }

  Future<void> _waitForRateLimit(String id, Duration wait) async {
    final resumeAt = DateTime.now().add(wait);
    final hh = resumeAt.hour.toString().padLeft(2, '0');
    final mm = resumeAt.minute.toString().padLeft(2, '0');
    await dao.updateFields(id, {
      'status': TranscriptStatus.rateLimited.name,
      'resume_at': resumeAt.millisecondsSinceEpoch,
      'status_message': 'Free quota reached, resuming at $hh:$mm',
    });
    await _cancellable(id, Future<void>.delayed(wait));
    await dao.updateFields(id, {
      'status': TranscriptStatus.transcribing.name,
      'resume_at': null,
    });
  }

  Future<String> _tailText(String id) async {
    final text = await dao.joinedText(id);
    return text.length > GroqConstants.contextTailChars
        ? text.substring(text.length - GroqConstants.contextTailChars)
        : text;
  }

  Future<void> _finish(String id) async {
    final text = await dao.joinedText(id);
    final trimmed = text.trim();
    final words = trimmed.isEmpty ? 0 : trimmed.split(RegExp(r'\s+')).length;
    final t = (await dao.getById(id))!;
    await dao.updateFields(id, {
      'full_text': text,
      'word_count': words,
      'status': TranscriptStatus.done.name,
      'progress': 1.0,
      'status_message': null,
      'resume_at': null,
    });
    final chunkDir = await _chunkDir(id);
    if (chunkDir.existsSync()) chunkDir.deleteSync(recursive: true);

    // Our copy of the source: playback uses the compressed audio, so drop it
    // unless it's a video the user chose to keep (their own file is untouched).
    final fresh = await dao.getById(id);
    final original = fresh?.originalMediaPath;
    final keep = (fresh?.isVideo ?? t.isVideo) && settings.keepOriginalVideo;
    final audio = fresh?.audioPath;
    if (!keep && original != null && audio != null && File(audio).existsSync()) {
      final f = File(original);
      if (f.existsSync()) f.deleteSync();
      await dao.updateFields(id, {'original_media_path': null});
    }
    await repo.enqueueSync(id);
    if (settings.notificationsEnabled) await notifications.showTranscriptReady(id, t.title);
  }

  Future<void> _fail(String id, String title, Object error) async {
    final message = friendlyError(error);
    await dao.updateFields(id, {
      'status': TranscriptStatus.failed.name,
      'status_message': message,
    });
    if (settings.notificationsEnabled) {
      await notifications.showTranscriptFailed(id, title, message);
    }
  }

  /// Writes progress to the DB (throttled) and the foreground notification.
  void _progress(String id, String title, double value, {bool persist = true}) {
    final last = _lastProgress[id] ?? -1;
    if (value - last < 0.01 && value < 1) return;
    _lastProgress[id] = value;
    if (persist) unawaited(dao.updateFields(id, {'progress': value}));
    final percent = (value * 100).round();
    unawaited(foreground.show('Transcribing $title · $percent%'));
  }

  static const int _enospc = 28;
}
