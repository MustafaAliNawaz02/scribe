import 'package:uuid/uuid.dart';

import '../../models/app_exception.dart';
import '../../models/enums.dart';
import '../../models/prompt_preset.dart';
import '../../utils/constants.dart';
import '../local_db/daos/outbox_dao.dart';
import '../local_db/daos/preset_dao.dart';
import '../local_db/database.dart';

class PresetRepository {
  PresetRepository(this._db, this._dao, this._outbox);
  final AppDatabase _db;
  final PresetDao _dao;
  final OutboxDao _outbox;
  static const _uuid = Uuid();

  Stream<List<PromptPreset>> watchAll() => _dao.watchAll();
  Future<PromptPreset?> getById(String id) => _dao.getById(id);

  Future<PromptPreset> create(String name, String body) async {
    await _validate(name, body);
    final now = DateTime.now().millisecondsSinceEpoch;
    final preset = PromptPreset(
      id: _uuid.v4(),
      name: name.trim(),
      body: body.trim(),
      sortOrder: await _dao.nextSortOrder(),
      createdAt: now,
      updatedAt: now,
    );
    await _save(preset);
    return preset;
  }

  Future<void> update(PromptPreset p, String name, String body) async {
    await _validate(name, body, exceptId: p.id);
    await _save(PromptPreset(
      id: p.id,
      name: name.trim(),
      body: body.trim(),
      sortOrder: p.sortOrder,
      createdAt: p.createdAt,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    ));
  }

  Future<void> delete(String id) => _db.transaction(() async {
        await _dao.delete(id);
        await _outbox.enqueue(EntityType.preset, id, OutboxOp.delete);
      });

  /// Saves a new order (drag to reorder); only changed rows are written.
  Future<void> reorder(List<PromptPreset> ordered) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    for (var i = 0; i < ordered.length; i++) {
      final p = ordered[i];
      if (p.sortOrder == i) continue;
      await _save(PromptPreset(
        id: p.id,
        name: p.name,
        body: p.body,
        sortOrder: i,
        createdAt: p.createdAt,
        updatedAt: now,
      ));
    }
  }

  /// "Restore defaults": adds any default preset whose name is missing.
  Future<void> restoreDefaults() async {
    for (final d in DefaultPresets.all) {
      if (!await _dao.nameExists(d.name)) await create(d.name, d.body);
    }
  }

  Future<void> _save(PromptPreset p) => _db.transaction(() async {
        await _dao.upsert(p);
        await _outbox.enqueue(EntityType.preset, p.id, OutboxOp.upsert);
      });

  Future<void> _validate(String name, String body, {String? exceptId}) async {
    final n = name.trim();
    final b = body.trim();
    if (n.isEmpty || n.length > DataConstants.presetNameMax) {
      throw const ValidationException('Preset name must be 1-${DataConstants.presetNameMax} characters');
    }
    if (b.length < DataConstants.presetBodyMin || b.length > DataConstants.presetBodyMax) {
      throw const ValidationException(
          'Preset text must be ${DataConstants.presetBodyMin}-${DataConstants.presetBodyMax} characters');
    }
    if (await _dao.nameExists(n, exceptId: exceptId)) {
      throw const ValidationException('A preset with this name already exists');
    }
  }
}
