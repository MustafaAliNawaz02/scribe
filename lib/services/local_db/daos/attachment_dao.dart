import '../../../models/attachment.dart';
import 'dao_base.dart';

class AttachmentDao extends BaseDao {
  AttachmentDao(super.db);

  static const _table = ['attachments'];

  Stream<List<Attachment>> watchForTranscript(String transcriptId) => watchRows(
          'SELECT * FROM attachments WHERE transcript_id = ? ORDER BY created_at',
          [transcriptId],
          _table)
      .map((rows) => rows.map(Attachment.fromMap).toList());

  Future<List<Attachment>> forTranscript(String transcriptId) async {
    final rows = await getRows(
        'SELECT * FROM attachments WHERE transcript_id = ? ORDER BY created_at', [transcriptId]);
    return rows.map(Attachment.fromMap).toList();
  }

  Future<Attachment?> getById(String id) async {
    final row = await getRow('SELECT * FROM attachments WHERE id = ?', [id]);
    return row == null ? null : Attachment.fromMap(row);
  }

  Future<void> upsert(Attachment a) => exec(
        'INSERT INTO attachments (id, transcript_id, local_path, storage_path, download_url, caption, '
        'width, height, size_bytes, upload_state, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?) '
        'ON CONFLICT(id) DO UPDATE SET local_path = excluded.local_path, download_url = excluded.download_url, '
        'caption = excluded.caption, upload_state = excluded.upload_state',
        [
          a.id, a.transcriptId, a.localPath, a.storagePath, a.downloadUrl, a.caption,
          a.width, a.height, a.sizeBytes, a.uploadState.name, a.createdAt,
        ],
        _table,
      );

  Future<void> setUploaded(String id, String url) => exec(
      "UPDATE attachments SET download_url = ?, upload_state = 'uploaded', local_path = NULL WHERE id = ?",
      [url, id],
      _table);

  Future<void> delete(String id) => exec('DELETE FROM attachments WHERE id = ?', [id], _table);
}
