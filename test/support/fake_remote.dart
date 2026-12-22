/// A stand-in for Supabase that behaves the way the real one does on the two
/// points the engine depends on: a row carries a rev the server sets, and an
/// update that names a stale rev matches nothing and comes back empty.
///
/// It also keys its rows the way the database does - by the table's own
/// identity - so a test that pushes two budgets or two months of one bill sees
/// two rows here, exactly as it would in Postgres.
library;

import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/remote.dart';

class FakeRemote implements Remote {
  final Map<String, Map<String, Row>> store = <String, Map<String, Row>>{};

  /// Set to make the next calls fail as if the phone had no network.
  bool offline = false;
  int calls = 0;

  /// Set to make the next pull fail the way a table with no updated_at does.
  Set<String> tablesWithoutUpdatedAt = <String>{};

  DateTime _now = DateTime.utc(2026, 12, 18, 12);
  String _stamp() {
    _now = _now.add(const Duration(seconds: 1));
    return _now.toIso8601String();
  }

  Map<String, Row> _table(String name) =>
      store.putIfAbsent(name, () => <String, Row>{});

  /// A row written by another device, or by hand, so tests can set up a
  /// disagreement without going through the engine.
  Row put(String table, Row row) {
    final String key = rowKey(table, row);
    final int rev = ((_table(table)[key]?['rev'] as num?)?.toInt() ?? 0) + 1;
    final Row stored = <String, dynamic>{
      ...row,
      'rev': rev,
      'updated_at': _stamp(),
      'deleted_at': row['deleted_at'],
    };
    _table(table)[key] = stored;
    return stored;
  }

  /// Write a row with an explicit revision, standing for a device that never
  /// heard about a later change: a stale copy arriving at the server.
  Row putAt(String table, Row row, int rev) {
    final Row stored = <String, dynamic>{
      ...row,
      'rev': rev,
      'updated_at': _stamp(),
      'deleted_at': row['deleted_at'],
    };
    _table(table)[rowKey(table, row)] = stored;
    return stored;
  }

  Row? _find(String table, Row match) {
    for (final Row row in _table(table).values) {
      bool same = true;
      for (final String k in match.keys) {
        if ('${row[k]}' != '${match[k]}') {
          same = false;
          break;
        }
      }
      if (same) return row;
    }
    return null;
  }

  void _maybeOffline() {
    calls++;
    if (offline) throw RemoteUnavailable('no network');
  }

  @override
  Future<List<Row>> selectSince(
    String table,
    String sinceIso, {
    int limit = 500, String? sinceId,
  }) async {
    _maybeOffline();
    // A table without updated_at answers 42703 on the real database, and the
    // adapter turns an unknown code into RemoteUnavailable. Reproduced here so
    // the failure is visible in a test rather than on his screen.
    if (tablesWithoutUpdatedAt.contains(table)) {
      // The adapter maps a missing column to a rejection, not to bad signal:
      // a schema fault is not something a retry fixes.
      throw RemoteRejected('42703', 'column "updated_at" does not exist');
    }
    final DateTime since = DateTime.parse(sinceIso);
    final List<Row> rows =
        _table(table).values
            .where(
              (Row r) => DateTime.parse('${r['updated_at']}').isAfter(since),
            )
            .toList()
          ..sort(
            (Row a, Row b) =>
                '${a['updated_at']}'.compareTo('${b['updated_at']}'),
          );
    return rows.take(limit).map((Row r) => Row.from(r)).toList();
  }

  @override
  Future<Row?> selectOne(String table, Row match) async {
    _maybeOffline();
    final Row? row = _find(table, match);
    return row == null ? null : Row.from(row);
  }

  @override
  Future<Row?> insert(String table, Row row) async {
    _maybeOffline();
    final String key = rowKey(table, row);
    if (_table(table).containsKey(key)) return null; // unique violation
    return put(table, row);
  }

  @override
  Future<Row?> update(
    String table,
    Row match,
    Row patch,
    int expectedRev,
  ) async {
    _maybeOffline();
    final Row? current = _find(table, match);
    if (current == null) return null;
    if (((current['rev'] as num?)?.toInt() ?? 0) != expectedRev) return null;
    final Row next = <String, dynamic>{...current, ...patch};
    return put(table, next);
  }

  @override
  Future<Row?> upsert(String table, Row row, String onConflict) async {
    _maybeOffline();
    final List<String> keys = onConflict
        .split(',')
        .map((String s) => s.trim())
        .toList();
    for (final Row existing in _table(table).values) {
      if (keys.every((String k) => '${existing[k]}' == '${row[k]}')) {
        final Row next = <String, dynamic>{...existing, ...row};
        return put(table, next);
      }
    }
    return put(table, row);
  }
}
