import 'package:uuid/uuid.dart';

import '../../models/app_exception.dart';
import '../../models/enums.dart';
import '../../models/folder.dart';
import '../../utils/constants.dart';
import '../local_db/daos/folder_dao.dart';
import '../local_db/daos/outbox_dao.dart';
import '../local_db/database.dart';

/// Folder CRUD: writes local row + outbox in one transaction.
class FolderRepository {
  FolderRepository(this._db, this._dao, this._outbox);
  final AppDatabase _db;
  final FolderDao _dao;
  final OutboxDao _outbox;
  static const _uuid = Uuid();

  Stream<List<Folder>> watchAll() => _dao.watchAll();
  Future<Folder?> getById(String id) => _dao.getById(id);
  Future<int> transcriptCount(String id) => _dao.countTranscripts(id);

  Future<Folder> create({
    required String name,
    required int color,
    String? vocabularyHint,
    String? defaultLanguage,
  }) async {
    final cleaned = await _validate(name, color, vocabularyHint);
    final now = DateTime.now().millisecondsSinceEpoch;
    final folder = Folder(
      id: _uuid.v4(),
      name: cleaned,
      color: color,
      vocabularyHint: _blankToNull(vocabularyHint),
      defaultLanguage: defaultLanguage,
      createdAt: now,
      updatedAt: now,
    );
    await _save(folder);
    return folder;
  }

  Future<void> update(Folder f, {String? name, int? color, String? vocabularyHint, String? defaultLanguage}) async {
    final newName = await _validate(name ?? f.name, color ?? f.color,
        vocabularyHint ?? f.vocabularyHint, exceptId: f.id);
    await _save(Folder(
      id: f.id,
      name: newName,
      color: color ?? f.color,
      vocabularyHint: vocabularyHint == null ? f.vocabularyHint : _blankToNull(vocabularyHint),
      defaultLanguage: defaultLanguage ?? f.defaultLanguage,
      createdAt: f.createdAt,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    ));
  }

  /// Transcripts inside move to "No folder".
  Future<void> delete(String id) => _db.transaction(() async {
        await _dao.delete(id);
        await _outbox.enqueue(EntityType.folder, id, OutboxOp.delete);
      });

  Future<void> _save(Folder f) => _db.transaction(() async {
        await _dao.upsert(f);
        await _outbox.enqueue(EntityType.folder, f.id, OutboxOp.upsert);
      });

  Future<String> _validate(String name, int color, String? hint, {String? exceptId}) async {
    final cleaned = name.trim();
    if (cleaned.isEmpty || cleaned.length > DataConstants.folderNameMax) {
      throw const ValidationException('Folder name must be 1-${DataConstants.folderNameMax} characters');
    }
    if (color < 0 || color >= DataConstants.folderColorCount) {
      throw const ValidationException('Pick one of the folder colours');
    }
    if ((hint ?? '').length > DataConstants.vocabularyHintMax) {
      throw const ValidationException('Vocabulary hint is too long');
    }
    if (await _dao.nameExists(cleaned, exceptId: exceptId)) {
      throw const ValidationException('A folder with this name already exists');
    }
    return cleaned;
  }

  String? _blankToNull(String? s) => (s == null || s.trim().isEmpty) ? null : s.trim();
}
