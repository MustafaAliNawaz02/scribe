import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../models/app_exception.dart';
import '../../models/attachment.dart';
import '../../models/enums.dart';
import '../../utils/constants.dart';
import '../image_service.dart';
import '../local_db/daos/attachment_dao.dart';
import '../local_db/daos/outbox_dao.dart';
import '../local_db/database.dart';

class AttachmentRepository {
  AttachmentRepository({
    required this.uid,
    required this.db,
    required this.dao,
    required this.outbox,
    required this.images,
    required this.docsDir,
  });

  final String uid;
  final AppDatabase db;
  final AttachmentDao dao;
  final OutboxDao outbox;
  final ImageService images;
  final Future<Directory> Function() docsDir;
  static const _uuid = Uuid();

  Stream<List<Attachment>> watch(String transcriptId) => dao.watchForTranscript(transcriptId);

  /// Compresses [source], stores the row as `pending` and queues the upload.
  Future<Attachment> add(String transcriptId, File source, {String? caption}) async {
    if ((caption ?? '').length > ImageConstants.captionMax) {
      throw const ValidationException('Caption must be at most ${ImageConstants.captionMax} characters');
    }
    final id = _uuid.v4();
    final docs = await docsDir();
    final target = p.join(docs.path, 'users', uid, 'attachments', '$id.jpg');
    final file = await images.compress(source, target);
    final a = Attachment(
      id: id,
      transcriptId: transcriptId,
      localPath: file.path,
      storagePath: '$uid/transcripts/$transcriptId/$id.jpg',
      caption: (caption ?? '').trim().isEmpty ? null : caption!.trim(),
      sizeBytes: await file.length(),
      uploadState: UploadState.pending,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    await db.transaction(() async {
      await dao.upsert(a);
      await outbox.enqueue(EntityType.attachment, id, OutboxOp.upsert);
    });
    return a;
  }

  /// Removes the row and queues deletion of the Supabase object and Firestore doc.
  Future<void> delete(Attachment a) async {
    final extra = jsonEncode({'transcriptId': a.transcriptId, 'storagePath': a.storagePath});
    await db.transaction(() async {
      await dao.delete(a.id);
      await outbox.enqueue(EntityType.attachment, a.id, OutboxOp.delete, extra: extra);
    });
    final local = a.localPath;
    if (local != null && File(local).existsSync()) File(local).deleteSync();
  }

  /// Updates the caption; an uploaded photo re-syncs its Firestore doc.
  Future<void> setCaption(Attachment a, String caption) async {
    if (caption.length > ImageConstants.captionMax) {
      throw const ValidationException('Caption must be at most ${ImageConstants.captionMax} characters');
    }
    final updated = Attachment(
      id: a.id,
      transcriptId: a.transcriptId,
      localPath: a.localPath,
      storagePath: a.storagePath,
      downloadUrl: a.downloadUrl,
      caption: caption.trim().isEmpty ? null : caption.trim(),
      width: a.width,
      height: a.height,
      sizeBytes: a.sizeBytes,
      uploadState: a.uploadState,
      createdAt: a.createdAt,
    );
    await db.transaction(() async {
      await dao.upsert(updated);
      await outbox.enqueue(EntityType.attachment, a.id, OutboxOp.upsert);
    });
  }

  /// Retry a failed upload.
  Future<void> retryUpload(Attachment a) => outbox.enqueue(EntityType.attachment, a.id, OutboxOp.upsert);
}
