import '../../../models/prompt_preset.dart';
import 'dao_base.dart';

class PresetDao extends BaseDao {
  PresetDao(super.db);

  static const _table = ['prompt_presets'];

  Stream<List<PromptPreset>> watchAll() =>
      watchRows('SELECT * FROM prompt_presets ORDER BY sort_order, created_at', const [], _table)
          .map((rows) => rows.map(PromptPreset.fromMap).toList());

  Future<PromptPreset?> getById(String id) async {
    final row = await getRow('SELECT * FROM prompt_presets WHERE id = ?', [id]);
    return row == null ? null : PromptPreset.fromMap(row);
  }

  Future<bool> nameExists(String name, {String? exceptId}) async {
    final row = await getRow(
        'SELECT 1 AS x FROM prompt_presets WHERE name = ? COLLATE NOCASE AND id != ?',
        [name, exceptId ?? '']);
    return row != null;
  }

  Future<int> nextSortOrder() async {
    final row = await getRow('SELECT COALESCE(MAX(sort_order), -1) + 1 AS n FROM prompt_presets');
    return (row?['n'] as int?) ?? 0;
  }

  Future<void> upsert(PromptPreset p) => exec(
        'INSERT INTO prompt_presets (id, name, body, sort_order, created_at, updated_at) '
        'VALUES (?, ?, ?, ?, ?, ?) '
        'ON CONFLICT(id) DO UPDATE SET name = excluded.name, body = excluded.body, '
        'sort_order = excluded.sort_order, updated_at = excluded.updated_at',
        [p.id, p.name, p.body, p.sortOrder, p.createdAt, p.updatedAt],
        _table,
      );

  Future<void> delete(String id) => exec('DELETE FROM prompt_presets WHERE id = ?', [id], _table);
}
