import '../../../models/enums.dart';
import '../../../models/outbox_item.dart';
import 'dao_base.dart';

class OutboxDao extends BaseDao {
  OutboxDao(super.db);

  static const _table = ['outbox'];

  /// Coalesces: a newer op for the same entity replaces the pending one.
  Future<void> enqueue(EntityType type, String entityId, OutboxOp op,
      {String? extra, int? nowMs}) {
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    return exec(
      'INSERT INTO outbox (entity_type, entity_id, op, extra, created_at) VALUES (?, ?, ?, ?, ?) '
      'ON CONFLICT(entity_type, entity_id) DO UPDATE SET op = excluded.op, '
      'extra = COALESCE(excluded.extra, outbox.extra), attempts = 0, next_attempt_at = 0, last_error = NULL',
      [type.name, entityId, op.name, extra, now],
      _table,
    );
  }

  Future<List<OutboxItem>> due(int nowMs) async {
    final rows = await getRows(
        'SELECT * FROM outbox WHERE next_attempt_at <= ? ORDER BY created_at, id', [nowMs]);
    return rows.map(OutboxItem.fromMap).toList();
  }

  Future<bool> hasPending(EntityType type, String entityId) async {
    final row = await getRow(
        'SELECT 1 AS x FROM outbox WHERE entity_type = ? AND entity_id = ?',
        [type.name, entityId]);
    return row != null;
  }

  Future<OutboxOp?> pendingOp(EntityType type, String entityId) async {
    final row = await getRow(
        'SELECT op FROM outbox WHERE entity_type = ? AND entity_id = ?', [type.name, entityId]);
    final op = row?['op'] as String?;
    return op == null ? null : OutboxOp.values.byName(op);
  }

  Future<void> remove(int id) => exec('DELETE FROM outbox WHERE id = ?', [id], _table);

  Future<void> markFailed(OutboxItem item, String error, int nowMs) {
    final attempts = item.attempts + 1;
    final backoffSeconds = (5 * (1 << attempts.clamp(0, 7))).clamp(5, 600);
    return exec(
      'UPDATE outbox SET attempts = ?, last_error = ?, next_attempt_at = ? WHERE id = ?',
      [attempts, error, nowMs + backoffSeconds * 1000, item.id],
      _table,
    );
  }

  /// Makes every queued row eligible immediately ("Sync now").
  Future<void> retryAllNow() =>
      exec('UPDATE outbox SET next_attempt_at = 0', const [], _table);

  Stream<List<OutboxItem>> watchAll() =>
      watchRows('SELECT * FROM outbox ORDER BY created_at, id', const [], _table)
          .map((rows) => rows.map(OutboxItem.fromMap).toList());
}
