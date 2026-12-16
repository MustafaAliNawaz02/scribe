import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/attachment.dart';
import '../models/folder.dart';
import '../models/prompt_preset.dart';
import '../models/segment.dart';
import '../models/transcript.dart';
import '../utils/constants.dart';

/// Maps local models to/from Firestore documents (PLAN.md section 6.3).
class FirestoreService {
  FirestoreService(this.uid, [FirebaseFirestore? db]) : _db = db ?? FirebaseFirestore.instance;
  final String uid;
  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> get userDoc =>
      _db.collection(AuthConstants.usersCollection).doc(uid);

  /// Deletes the user document and everything under it (account deletion).
  Future<void> deleteAllUserData() async {
    final refs = <DocumentReference>[];
    for (final t in (await transcripts.get()).docs) {
      for (final sub in const ['segmentChunks', 'attachments']) {
        refs.addAll((await t.reference.collection(sub).get()).docs.map((d) => d.reference));
      }
      refs.add(t.reference);
    }
    for (final c in [folders, presets]) {
      refs.addAll((await c.get()).docs.map((d) => d.reference));
    }
    refs.add(userDoc);
    for (var i = 0; i < refs.length; i += 400) {
      final batch = _db.batch();
      for (final r in refs.skip(i).take(400)) {
        batch.delete(r);
      }
      await batch.commit();
    }
  }
  CollectionReference<Map<String, dynamic>> get folders => userDoc.collection('folders');
  CollectionReference<Map<String, dynamic>> get presets => userDoc.collection('presets');
  CollectionReference<Map<String, dynamic>> get transcripts => userDoc.collection('transcripts');

  static Timestamp ts(int ms) => Timestamp.fromMillisecondsSinceEpoch(ms);
  static int ms(Object? t) => t is Timestamp ? t.millisecondsSinceEpoch : 0;

  // ---- folders ----

  Future<void> setFolder(Folder f) => folders.doc(f.id).set({
        'name': f.name,
        'color': f.color,
        'vocabularyHint': f.vocabularyHint,
        'defaultLanguage': f.defaultLanguage,
        'createdAt': ts(f.createdAt),
        'updatedAt': ts(f.updatedAt),
      });

  Future<void> deleteFolder(String id) => folders.doc(id).delete();

  static Folder folderFrom(String id, Map<String, dynamic> d) => Folder(
        id: id,
        name: d['name'] as String? ?? '',
        color: d['color'] as int? ?? 0,
        vocabularyHint: d['vocabularyHint'] as String?,
        defaultLanguage: d['defaultLanguage'] as String?,
        createdAt: ms(d['createdAt']),
        updatedAt: ms(d['updatedAt']),
      );

  // ---- presets ----

  Future<void> setPreset(PromptPreset p) => presets.doc(p.id).set({
        'name': p.name,
        'body': p.body,
        'sortOrder': p.sortOrder,
        'createdAt': ts(p.createdAt),
        'updatedAt': ts(p.updatedAt),
      });

  Future<void> deletePreset(String id) => presets.doc(id).delete();

  static PromptPreset presetFrom(String id, Map<String, dynamic> d) => PromptPreset(
        id: id,
        name: d['name'] as String? ?? '',
        body: d['body'] as String? ?? '',
        sortOrder: d['sortOrder'] as int? ?? 0,
        createdAt: ms(d['createdAt']),
        updatedAt: ms(d['updatedAt']),
      );

  /// Writes the default presets for a brand-new account (batch, one round trip).
  Future<void> seedDefaultPresets() async {
    final batch = _db.batch();
    final now = DateTime.now().millisecondsSinceEpoch;
    var order = 0;
    for (final d in DefaultPresets.all) {
      final ref = presets.doc();
      batch.set(ref, {
        'name': d.name,
        'body': d.body,
        'sortOrder': order++,
        'createdAt': ts(now),
        'updatedAt': ts(now),
      });
    }
    batch.set(userDoc, {'presetsSeeded': true}, SetOptions(merge: true));
    await batch.commit();
  }

  // ---- transcripts ----

  /// Writes the main doc plus segmentChunks (400 per doc) and removes stale chunks.
  Future<void> setTranscript(Transcript t, List<Segment> segments) async {
    final chunkCount = (segments.length / DataConstants.segmentsPerChunkDoc).ceil();
    final doc = transcripts.doc(t.id);
    final preview = t.fullText.length > DataConstants.previewChars
        ? t.fullText.substring(0, DataConstants.previewChars)
        : t.fullText;

    // Chunk docs first so a reader never sees a main doc without its content.
    var batch = _db.batch();
    var ops = 0;
    Future<void> flush() async {
      if (ops == 0) return;
      await batch.commit();
      batch = _db.batch();
      ops = 0;
    }

    for (var i = 0; i < chunkCount; i++) {
      final slice = segments.skip(i * DataConstants.segmentsPerChunkDoc)
          .take(DataConstants.segmentsPerChunkDoc);
      batch.set(doc.collection('segmentChunks').doc(i.toString().padLeft(3, '0')), {
        'index': i,
        'segments': [
          for (final s in slice) {'s': s.startMs, 'e': s.endMs, 't': s.text, 'ed': s.edited},
        ],
      });
      if (++ops >= DataConstants.firestoreBatchLimit) await flush();
    }
    final existing = await doc.collection('segmentChunks').get();
    for (final stale in existing.docs) {
      final idx = stale.data()['index'] as int? ?? 0;
      if (idx >= chunkCount) {
        batch.delete(stale.reference);
        if (++ops >= DataConstants.firestoreBatchLimit) await flush();
      }
    }
    await flush();

    await doc.set({
      'title': t.title,
      'folderId': t.folderId,
      'tags': t.tags,
      'sourceType': t.sourceType.name,
      'originalFileName': t.originalFileName,
      'isVideo': t.isVideo,
      'durationMs': t.durationMs,
      'fileSizeBytes': t.fileSizeBytes,
      'language': t.language,
      'detectedLanguage': t.detectedLanguage,
      'vocabularyHint': t.vocabularyHint,
      'wordCount': t.wordCount,
      'preview': preview,
      'isFavorite': t.isFavorite,
      'segmentChunkCount': chunkCount,
      'schemaVersion': DataConstants.schemaVersion,
      'createdAt': ts(t.createdAt),
      'updatedAt': ts(t.updatedAt),
    });
  }

  Future<void> deleteTranscript(String id) async {
    final doc = transcripts.doc(id);
    for (final sub in ['segmentChunks', 'attachments']) {
      final snap = await doc.collection(sub).get();
      var batch = _db.batch();
      var ops = 0;
      for (final d in snap.docs) {
        batch.delete(d.reference);
        if (++ops >= DataConstants.firestoreBatchLimit) {
          await batch.commit();
          batch = _db.batch();
          ops = 0;
        }
      }
      if (ops > 0) await batch.commit();
    }
    await doc.delete();
  }

  Future<List<Segment>> fetchSegments(String transcriptId) async {
    final snap = await transcripts.doc(transcriptId).collection('segmentChunks').get();
    final docs = snap.docs.toList()
      ..sort((a, b) => ((a.data()['index'] as int?) ?? 0).compareTo((b.data()['index'] as int?) ?? 0));
    final out = <Segment>[];
    var idx = 0;
    for (final d in docs) {
      final chunk = d.data()['index'] as int? ?? 0;
      for (final raw in (d.data()['segments'] as List? ?? const [])) {
        final m = raw as Map<String, dynamic>;
        out.add(Segment(
          transcriptId: transcriptId,
          idx: idx++,
          chunkIndex: chunk,
          startMs: m['s'] as int? ?? 0,
          endMs: m['e'] as int? ?? 0,
          text: m['t'] as String? ?? '',
          edited: m['ed'] as bool? ?? false,
        ));
      }
    }
    return out;
  }

  /// A transcript pulled from the cloud: done, with no local audio.
  static Transcript transcriptFrom(String id, Map<String, dynamic> d) => Transcript(
        id: id,
        title: d['title'] as String? ?? '',
        folderId: d['folderId'] as String?,
        tags: (d['tags'] as List? ?? const []).cast<String>(),
        sourceType: SourceType.parse(d['sourceType'] as String?),
        originalFileName: d['originalFileName'] as String? ?? '',
        isVideo: d['isVideo'] as bool? ?? false,
        durationMs: d['durationMs'] as int?,
        fileSizeBytes: d['fileSizeBytes'] as int? ?? 0,
        language: d['language'] as String? ?? 'auto',
        detectedLanguage: d['detectedLanguage'] as String?,
        vocabularyHint: d['vocabularyHint'] as String?,
        status: TranscriptStatus.done,
        progress: 1,
        wordCount: d['wordCount'] as int? ?? 0,
        isFavorite: d['isFavorite'] as bool? ?? false,
        createdAt: ms(d['createdAt']),
        updatedAt: ms(d['updatedAt']),
      );

  // ---- attachments ----

  Future<void> setAttachment(Attachment a) =>
      transcripts.doc(a.transcriptId).collection('attachments').doc(a.id).set({
        'storagePath': a.storagePath,
        'downloadUrl': a.downloadUrl,
        'caption': a.caption,
        'width': a.width,
        'height': a.height,
        'sizeBytes': a.sizeBytes,
        'createdAt': ts(a.createdAt),
      });

  /// Attachments of a pulled transcript (already uploaded, so state = uploaded).
  Future<List<Attachment>> fetchAttachments(String transcriptId) async {
    final snap = await transcripts.doc(transcriptId).collection('attachments').get();
    return [
      for (final d in snap.docs)
        if (d.data()['downloadUrl'] is String)
          Attachment(
            id: d.id,
            transcriptId: transcriptId,
            storagePath: d.data()['storagePath'] as String? ?? '',
            downloadUrl: d.data()['downloadUrl'] as String,
            caption: d.data()['caption'] as String?,
            width: d.data()['width'] as int?,
            height: d.data()['height'] as int?,
            sizeBytes: d.data()['sizeBytes'] as int?,
            uploadState: UploadState.uploaded,
            createdAt: ms(d.data()['createdAt']),
          ),
    ];
  }

  Future<void> deleteAttachment(String transcriptId, String id) =>
      transcripts.doc(transcriptId).collection('attachments').doc(id).delete();

  // ---- profile ----

  Future<void> updateProfile(Map<String, Object?> fields) =>
      userDoc.set({...fields, 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
}
