import 'package:drift/drift.dart';

import '../database.dart' show AppDatabase;

typedef Row = Map<String, Object?>;

/// Shared helpers for the hand-written DAOs. Queries are plain SQL against the
/// schema in tables.drift; reactive streams are invalidated per table.
abstract class BaseDao {
  BaseDao(this.db);
  final AppDatabase db;

  Set<ResultSetImplementation> _tables(List<String> names) =>
      db.allTables.where((t) => names.contains(t.actualTableName)).toSet();

  Variable _v(Object? o) {
    if (o == null) return const Variable<String>(null);
    if (o is String) return Variable<String>(o);
    if (o is bool) return Variable<int>(o ? 1 : 0);
    if (o is int) return Variable<int>(o);
    if (o is double) return Variable<double>(o);
    throw ArgumentError('Unsupported SQL argument type: ${o.runtimeType}');
  }

  Stream<List<Row>> watchRows(String sql, List<Object?> args, List<String> tables) => db
      .customSelect(sql, variables: args.map(_v).toList(), readsFrom: _tables(tables))
      .watch()
      .map((rows) => rows.map((r) => r.data).toList());

  Future<List<Row>> getRows(String sql, [List<Object?> args = const []]) async {
    final rows = await db.customSelect(sql, variables: args.map(_v).toList()).get();
    return rows.map((r) => r.data).toList();
  }

  Future<Row?> getRow(String sql, [List<Object?> args = const []]) async {
    final rows = await getRows(sql, args);
    return rows.isEmpty ? null : rows.first;
  }

  /// Runs a write and notifies listeners of [tables].
  Future<int> exec(String sql, List<Object?> args, List<String> tables) =>
      db.customUpdate(sql, variables: args.map(_v).toList(), updates: _tables(tables));
}
