import 'enums.dart';

class OutboxItem {
  const OutboxItem({
    required this.id,
    required this.entityType,
    required this.entityId,
    required this.op,
    this.extra,
    required this.createdAt,
    required this.attempts,
    required this.nextAttemptAt,
    this.lastError,
  });

  factory OutboxItem.fromMap(Map<String, Object?> m) => OutboxItem(
        id: m['id']! as int,
        entityType: EntityType.values.byName(m['entity_type']! as String),
        entityId: m['entity_id']! as String,
        op: OutboxOp.values.byName(m['op']! as String),
        extra: m['extra'] as String?,
        createdAt: m['created_at']! as int,
        attempts: m['attempts']! as int,
        nextAttemptAt: m['next_attempt_at']! as int,
        lastError: m['last_error'] as String?,
      );

  final int id;
  final EntityType entityType;
  final String entityId;
  final OutboxOp op;
  final String? extra;
  final int createdAt;
  final int attempts;
  final int nextAttemptAt;
  final String? lastError;
}
