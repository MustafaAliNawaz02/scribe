import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/outbox_item.dart';
import '../models/sync_status.dart';
import '../models/transcript.dart';
import '../utils/constants.dart';
import '../utils/logger.dart';
import 'connectivity_service.dart';
import 'firestore_service.dart';
import 'local_db/daos/attachment_dao.dart';
import 'local_db/daos/folder_dao.dart';
import 'local_db/daos/outbox_dao.dart';
import 'local_db/daos/preset_dao.dart';
import 'local_db/daos/transcript_dao.dart';
import 'storage_service.dart';

/// Pushes the outbox to Firestore and pulls remote changes into drift.
/// Conflicts: last write wins on `updatedAt`.
class SyncService {
  SyncService({
    required this.remote,
    required this.connectivity,
    required this.outbox,
    required this.transcripts,
    required this.folders,
    required this.presets,
    required this.attachments,
    this.files,
  });

  static const _tag = 'SyncService';

  final FirestoreService remote;
  final ConnectivityService connectivity;
  final OutboxDao outbox;
  final TranscriptDao transcripts;
  final FolderDao folders;
  final PresetDao presets;
  final AttachmentDao attachments;
  final RemoteFileStore? files;

  final _status = StreamController<SyncStatus>.broadcast();
  final _subs = <StreamSubscription<dynamic>>[];
  Timer? _retryTimer;
  bool _running = false;
  bool _pushing = false;
  bool _pushAgain = false;
  bool _online = true;
  List<OutboxItem> _queue = const [];
  String? _permissionError;

  Stream<SyncStatus> get status => _status.stream;

  SyncStatus get currentStatus {
    if (_pushing) return const SyncingStatus();
    final errors = _queue.where((i) => i.lastError != null).length;
    if (errors > 0) return ErrorStatus(errors);
    if (!_online) return const OfflineStatus();
    if (_queue.isNotEmpty) return PendingStatus(_queue.length);
    return const SyncedStatus();
  }

  /// Items waiting to sync (for the sync sheet).
  Stream<List<OutboxItem>> get pendingItems => outbox.watchAll();

  void _emit() {
    if (!_status.isClosed) _status.add(currentStatus);
  }

  Future<void> start() async {
    if (_running) return;
    _running = true;
    _online = await connectivity.isOnline;
    _subs.add(outbox.watchAll().listen((items) {
      _queue = items;
      _emit();
      unawaited(push());
    }));
    _subs.add(connectivity.onlineChanges.listen((online) {
      _online = online;
      _emit();
      if (online) unawaited(push());
    }));
    unawaited(_startPull());
  }

  Future<void> stop() async {
    _running = false;
    _retryTimer?.cancel();
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
  }

  Future<void> dispose() async {
    await stop();
    await _status.close();
  }

  /// "Sync now" button / app resume.
  Future<void> syncNow() async {
    await outbox.retryAllNow();
    await push();
  }

  // ------------------------------------------------------------------ push

  Future<void> push() async {
    if (!_running) return;
    if (_pushing) {
      _pushAgain = true;
      return;
    }
    if (!await connectivity.isOnline) return;
    _pushing = true;
    _emit();
    try {
      do {
        _pushAgain = false;
        final items = await outbox.due(DateTime.now().millisecondsSinceEpoch);
        for (final item in items) {
          if (!_running) break;
          await _pushOne(item);
        }
      } while (_pushAgain && _running);
    } finally {
      _pushing = false;
      _emit();
      await _scheduleRetry();
    }
  }

  Future<void> _pushOne(OutboxItem item) async {
    try {
      await _process(item).timeout(DataConstants.remoteTimeout);
      await outbox.remove(item.id);
      _permissionError = null;
    } catch (e, st) {
      Log.e(_tag, 'Push failed for ${item.entityType.name}/${item.entityId}', e, st);
      if (e is FirebaseException && e.code == 'permission-denied') {
        _permissionError = "You don't have permission to do that. Try signing out and in again.";
      }
      await outbox.markFailed(item, _permissionError ?? e.toString(),
          DateTime.now().millisecondsSinceEpoch);
    }
  }

  Future<void> _scheduleRetry() async {
    _retryTimer?.cancel();
    if (!_running) return;
    final rows = await outbox.due(1 << 62);
    if (rows.isEmpty) return;
    final next = rows.map((r) => r.nextAttemptAt).reduce((a, b) => a < b ? a : b);
    final wait = next - DateTime.now().millisecondsSinceEpoch;
    if (wait <= 0) return;
    _retryTimer = Timer(Duration(milliseconds: wait), () => unawaited(push()));
  }

  Future<void> _process(OutboxItem item) async {
    final extra = item.extra == null ? <String, dynamic>{} : jsonDecode(item.extra!) as Map<String, dynamic>;
    switch (item.entityType) {
      case EntityType.folder:
        if (item.op == OutboxOp.delete) {
          await remote.deleteFolder(item.entityId);
        } else {
          final f = await folders.getById(item.entityId);
          if (f != null) await remote.setFolder(f);
        }
      case EntityType.preset:
        if (item.op == OutboxOp.delete) {
          await remote.deletePreset(item.entityId);
        } else {
          final p = await presets.getById(item.entityId);
          if (p != null) await remote.setPreset(p);
        }
      case EntityType.transcript:
        if (item.op == OutboxOp.delete) {
          await remote.deleteTranscript(item.entityId);
          final paths = (extra['storagePaths'] as List? ?? const []).cast<String>();
          if (paths.isNotEmpty) await files?.delete(paths);
        } else {
          final t = await transcripts.getById(item.entityId);
          // Only finished transcripts are pushed.
          if (t != null && t.status == TranscriptStatus.done) {
            await remote.setTranscript(t, await transcripts.segments(t.id));
          }
        }
      case EntityType.attachment:
        if (item.op == OutboxOp.delete) {
          final tid = extra['transcriptId'] as String?;
          final path = extra['storagePath'] as String?;
          if (path != null) await files?.delete([path]);
          if (tid != null) await remote.deleteAttachment(tid, item.entityId);
        } else {
          var a = await attachments.getById(item.entityId);
          if (a == null) return;
          if (a.uploadState != UploadState.uploaded && a.localPath != null && files != null) {
            final url = await files!.upload(a.storagePath, File(a.localPath!));
            await attachments.setUploaded(a.id, url);
            a = await attachments.getById(a.id);
          }
          if (a != null && a.downloadUrl != null) await remote.setAttachment(a);
        }
      case EntityType.profile:
        await remote.updateProfile(extra);
    }
  }

  // ------------------------------------------------------------------ pull

  Future<void> _startPull() async {
    // Folders first so transcripts never reference a missing folder (FK).
    final foldersReady = Completer<void>();
    _subs.add(remote.folders.snapshots(includeMetadataChanges: true).listen((snap) async {
      if (snap.metadata.hasPendingWrites) return;
      for (final c in snap.docChanges) {
        await _applyFolder(c);
      }
      if (!foldersReady.isCompleted) foldersReady.complete();
    }, onError: (Object e) => Log.e(_tag, 'folder listener', e)));

    var presetsChecked = false;
    _subs.add(remote.presets.snapshots(includeMetadataChanges: true).listen((snap) async {
      if (snap.metadata.hasPendingWrites) return;
      for (final c in snap.docChanges) {
        await _applyPreset(c);
      }
      // Accounts that never got the defaults (e.g. created before seeding
      // existed) get them once, on the first answer from the server.
      if (!presetsChecked && !snap.metadata.isFromCache) {
        presetsChecked = true;
        if (snap.docs.isEmpty) await _seedPresetsOnce();
      }
    }, onError: (Object e) => Log.e(_tag, 'preset listener', e)));

    await foldersReady.future.timeout(const Duration(seconds: 15), onTimeout: () {});
    if (!_running) return;
    _subs.add(remote.transcripts.snapshots(includeMetadataChanges: true).listen((snap) async {
      if (snap.metadata.hasPendingWrites) return;
      for (final c in snap.docChanges) {
        await _applyTranscript(c);
      }
    }, onError: (Object e) => Log.e(_tag, 'transcript listener', e)));
  }

  /// The `presetsSeeded` flag on the user doc stops a user who deleted every
  /// preset from getting them back on the next launch.
  Future<void> _seedPresetsOnce() async {
    try {
      final user = await remote.userDoc.get();
      if (user.data()?['presetsSeeded'] == true) return;
      await remote.seedDefaultPresets(); // also sets presetsSeeded
    } catch (e, st) {
      Log.e(_tag, 'seed presets', e, st);
    }
  }

  Future<void> _applyFolder(DocumentChange<Map<String, dynamic>> c) async {
    try {
      final id = c.doc.id;
      if (c.type == DocumentChangeType.removed) {
        if (await outbox.pendingOp(EntityType.folder, id) != OutboxOp.upsert) {
          await folders.delete(id);
        }
        return;
      }
      if (await outbox.hasPending(EntityType.folder, id)) return;
      final incoming = FirestoreService.folderFrom(id, c.doc.data() ?? {});
      final local = await folders.getById(id);
      if (local == null || incoming.updatedAt > local.updatedAt) await folders.upsert(incoming);
    } catch (e, st) {
      Log.e(_tag, 'apply folder', e, st);
    }
  }

  Future<void> _applyPreset(DocumentChange<Map<String, dynamic>> c) async {
    try {
      final id = c.doc.id;
      if (c.type == DocumentChangeType.removed) {
        if (await outbox.pendingOp(EntityType.preset, id) != OutboxOp.upsert) {
          await presets.delete(id);
        }
        return;
      }
      if (await outbox.hasPending(EntityType.preset, id)) return;
      final incoming = FirestoreService.presetFrom(id, c.doc.data() ?? {});
      final local = await presets.getById(id);
      if (local == null || incoming.updatedAt > local.updatedAt) await presets.upsert(incoming);
    } catch (e, st) {
      Log.e(_tag, 'apply preset', e, st);
    }
  }

  Future<void> _applyTranscript(DocumentChange<Map<String, dynamic>> c) async {
    try {
      final id = c.doc.id;
      if (c.type == DocumentChangeType.removed) {
        if (await outbox.pendingOp(EntityType.transcript, id) != OutboxOp.upsert) {
          await transcripts.delete(id);
        }
        return;
      }
      if (await outbox.hasPending(EntityType.transcript, id)) return;
      final incoming = FirestoreService.transcriptFrom(id, c.doc.data() ?? {});
      final local = await transcripts.getById(id);
      if (local != null && incoming.updatedAt <= local.updatedAt) return;

      final segments = await remote.fetchSegments(id);
      final fullText = segments.map((s) => s.text.trim()).join(' ');
      final merged = Transcript(
        id: incoming.id,
        title: incoming.title,
        folderId: incoming.folderId,
        tags: incoming.tags,
        sourceType: incoming.sourceType,
        originalFileName: incoming.originalFileName,
        originalMediaPath: local?.originalMediaPath,
        audioPath: local?.audioPath, // null on a fresh device: "Audio isn't on this device"
        isVideo: incoming.isVideo,
        durationMs: incoming.durationMs,
        fileSizeBytes: incoming.fileSizeBytes,
        language: incoming.language,
        detectedLanguage: incoming.detectedLanguage,
        vocabularyHint: incoming.vocabularyHint,
        status: TranscriptStatus.done,
        progress: 1,
        fullText: fullText,
        wordCount: incoming.wordCount,
        isFavorite: incoming.isFavorite,
        createdAt: incoming.createdAt,
        updatedAt: incoming.updatedAt,
      );
      await transcripts.upsert(merged);
      await transcripts.deleteAllSegments(id);
      await transcripts.insertSegments(segments);
      await transcripts.updateFields(id, {'full_text': fullText}, nowMs: incoming.updatedAt);
      // Photos come back too (restore after reinstall / second device).
      for (final a in await remote.fetchAttachments(id)) {
        if (await outbox.hasPending(EntityType.attachment, a.id)) continue;
        final existing = await attachments.getById(a.id);
        if (existing == null || existing.uploadState != UploadState.uploaded) {
          await attachments.upsert(a);
        }
      }
    } catch (e, st) {
      Log.e(_tag, 'apply transcript', e, st);
    }
  }
}
