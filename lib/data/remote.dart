/// The database, as the engine needs it.
///
/// One method per PostgREST call the app makes. A real implementation wraps
/// `supabase_flutter`; the tests use a fake that behaves the same way, including
/// the one rule that matters: an update that names a stale revision matches no
/// row and comes back empty.
///
/// A row is named by a [match] map, not by an id string: a budget is named by its
/// category and a bill period by its bill and month, so the adapter filters with
/// `.match(...)` and the engine never has to know which table has which key.
library;

import 'ledger.dart';

/// A call that failed for a reason worth retrying (offline, 5xx, timeout).
class RemoteUnavailable implements Exception {
  RemoteUnavailable(this.message);
  final String message;
  @override
  String toString() => 'RemoteUnavailable: $message';
}

/// A call the server refused and a retry will not fix.
class RemoteRejected implements Exception {
  RemoteRejected(this.code, this.message);
  final String code;
  final String message;
  @override
  String toString() => 'RemoteRejected($code): $message';
}

abstract class Remote {
  /// Rows of [table] with updated_at greater than [sinceIso], oldest first.
  ///
  /// Every synced table has updated_at. A table without it answers 42703, which
  /// is not a network problem: it is a schema that has drifted from this
  /// contract, and it must be fixed in the schema, not retried.
  /// Rows changed after [sinceIso], oldest first, at most [limit].
  ///
  /// [sinceId] breaks the tie when more than a page of rows share one
  /// `updated_at`: the next page starts strictly after `(sinceIso, sinceId)`
  /// instead of after the timestamp alone, which would drop the rest of a
  /// group written in one statement. A remote that cannot page that way may
  /// ignore it.
  Future<List<Row>> selectSince(
    String table,
    String sinceIso, {
    int limit = 500,
    String? sinceId,
  });

  /// One row by its identity, or null when the policy hides it or it is not
  /// there.
  Future<Row?> selectOne(String table, Row match);

  /// Insert, and return the row as stored (with its rev). Null when a row with
  /// that identity already exists, which is how a retried insert is recognised.
  Future<Row?> insert(String table, Row row);

  /// Update only if the row is still at [expectedRev]. Null when it moved on.
  Future<Row?> update(String table, Row match, Row patch, int expectedRev);

  /// Insert or update on a key, and return the row as stored.
  Future<Row?> upsert(String table, Row row, String onConflict);
}
