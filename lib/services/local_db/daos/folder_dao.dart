import '../../../models/folder.dart';
import 'dao_base.dart';

class FolderDao extends BaseDao {
  FolderDao(super.db);

  static const _table = ['folders'];

  Stream<List<Folder>> watchAll() => watchRows(
          'SELECT * FROM folders ORDER BY name COLLATE NOCASE', const [], _table)
      .map((rows) => rows.map(Folder.fromMap).toList());

  Future<Folder?> getById(String id) async {
    final row = await getRow('SELECT * FROM folders WHERE id = ?', [id]);
    return row == null ? null : Folder.fromMap(row);
  }

  Future<bool> nameExists(String name, {String? exceptId}) async {
    final row = await getRow(
        'SELECT 1 AS x FROM folders WHERE name = ? COLLATE NOCASE AND id != ?',
        [name, exceptId ?? '']);
    return row != null;
  }

  Future<int> countTranscripts(String folderId) async {
    final row = await getRow(
        'SELECT COUNT(*) AS c FROM transcripts WHERE folder_id = ?', [folderId]);
    return (row?['c'] as int?) ?? 0;
  }

  Future<void> upsert(Folder f) => exec(
        'INSERT INTO folders (id, name, color, vocabulary_hint, default_language, created_at, updated_at) '
        'VALUES (?, ?, ?, ?, ?, ?, ?) '
        'ON CONFLICT(id) DO UPDATE SET name = excluded.name, color = excluded.color, '
        'vocabulary_hint = excluded.vocabulary_hint, default_language = excluded.default_language, '
        'updated_at = excluded.updated_at',
        [f.id, f.name, f.color, f.vocabularyHint, f.defaultLanguage, f.createdAt, f.updatedAt],
        _table,
      );

  /// Transcripts in the folder get folder_id = NULL via ON DELETE SET NULL.
  Future<void> delete(String id) =>
      exec('DELETE FROM folders WHERE id = ?', [id], ['folders', 'transcripts']);
}
