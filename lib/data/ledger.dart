/// The seven collections, as rows.
///
/// A reference for `lib/data/` in the app: the parts that decide whether a save
/// is safe, written so they can be read, run and tested on their own. It has no
/// dependencies and no Flutter, so `dart run bin/checks.dart` exercises the
/// exact rules the app will use.
library;

/// A ledger row, as the database holds it: the columns of one table.
typedef Row = Map<String, dynamic>;

/// How a table names one of its rows.
///
/// Most tables have an `id`. Two do not, and they are the two that lost rows
/// when this file assumed one: a budget is identified by its category, and a
/// bill period by its bill and its month. Keying either by `row['id']` puts
/// every row under the string `null`, and the last one silently wins - two
/// budgets become one, two paid months become one.
///
/// Every lookup, every merge, every tombstone and every operation goes through
/// [rowMatch] and [rowKey]. Nothing reads `row['id']` directly.
Row rowMatch(String table, Row row) {
  switch (table) {
    case 'budgets':
      return <String, dynamic>{'category_id': row['category_id']};
    case 'bill_periods':
      return <String, dynamic>{
        'bill_id': row['bill_id'],
        'period': row['period'],
      };
    case 'installment_payments':
      return <String, dynamic>{
        'installment_id': row['installment_id'],
        'period': row['period'],
      };
    default:
      return <String, dynamic>{'id': row['id']};
  }
}

/// The string a row is filed under in the ledger: its identity columns joined.
/// Only ever used as a map key and in a message; the database is asked with
/// [rowMatch], never with this string.
String rowKey(String table, Row row) {
  final Row m = rowMatch(table, row);
  return m.values.map((dynamic v) => '$v').join('|');
}

/// One row in the local ledger, with what the sync needs to know about it.
class LedgerRow {
  LedgerRow(this.row, {required this.key, this.rev = 0, this.pending = false});

  Row row;

  /// The identity, as [rowKey] gives it. Kept so a row can be filed without
  /// knowing which table it came from.
  final String key;

  int rev;

  /// True while an operation on this row is still in the outbox. A pull never
  /// overwrites a row in this state: the local edit is newer by definition.
  bool pending;
}

/// What a table can do, from the engine's point of view.
enum TableOp { insert, update, upsert }

/// One operation waiting to reach the database.
class SyncOp {
  SyncOp({
    required this.id,
    required this.table,
    required this.kind,
    required this.row,
    required this.match,
    this.expectedRev = 0,
    this.onConflict = '',
    this.tries = 0,
    this.nextAttempt,
    this.parked = false,
  });

  /// The operation's own id, so a replay after a timeout is recognisable.
  final String id;
  final String table;
  final TableOp kind;

  /// The row to send: the whole row for an insert, only the changed columns for
  /// an update.
  final Row row;

  /// The columns that name the row being written, from [rowMatch]. Carried
  /// because an update's [row] holds only what changed, which is not enough to
  /// say which row it was.
  final Row match;

  int expectedRev;
  final String onConflict;

  int tries;
  DateTime? nextAttempt;

  /// True once the engine has given up retrying: the change is still here, and
  /// the screen says so, but nothing more is sent until the user asks.
  bool parked;

  /// What the database said when it refused this row, in its own words and with
  /// the table named. Kept on the operation so a screen that asks again - a
  /// second save, a relaunch, a tap on Save after the toast has gone - gets the
  /// same sentence instead of a silence.
  String refusal = '';

  String get rowId => rowKey(table, match);

  Row toJson() => <String, dynamic>{
    'id': id,
    'table': table,
    'kind': kind.name,
    'row': row,
    'match': match,
    'expected_rev': expectedRev,
    'on_conflict': onConflict,
    'tries': tries,
    'next_attempt': nextAttempt?.toUtc().toIso8601String(),
    'parked': parked,
  };

  static SyncOp fromJson(Row j) => SyncOp(
    id: '${j['id']}',
    table: '${j['table']}',
    kind: TableOp.values.firstWhere((TableOp k) => k.name == j['kind']),
    row: Map<String, dynamic>.from(j['row'] as Map),
    match: Map<String, dynamic>.from(j['match'] as Map),
    expectedRev: (j['expected_rev'] as num?)?.toInt() ?? 0,
    onConflict: '${j['on_conflict'] ?? ''}',
    tries: (j['tries'] as num?)?.toInt() ?? 0,
    nextAttempt: j['next_attempt'] == null
        ? null
        : DateTime.tryParse('${j['next_attempt']}'),
    parked: j['parked'] == true,
  );
}

/// Something the user should be told about, once.
class Notice {
  Notice(this.table, this.rowId, this.kind, this.detail);

  final String table;
  final String rowId;

  /// conflict, parked, or merged.
  final String kind;

  /// Plain words for the screen. For a conflict, both numbers.
  final String detail;
}

/// The whole local picture: rows by table, the tombstones, the watermarks and
/// the queue.
class Ledger {
  final Map<String, Map<String, LedgerRow>> tables =
      <String, Map<String, LedgerRow>>{};

  /// key -> the revision of the tombstone. A row deleted here or elsewhere stays
  /// known, so a stale server row cannot bring it back.
  final Map<String, Map<String, int>> tombstones = <String, Map<String, int>>{};

  /// table -> the newest updated_at seen, as an ISO string.
  final Map<String, String> watermarks = <String, String>{};

  final List<SyncOp> outbox = <SyncOp>[];
  final List<Notice> notices = <Notice>[];

  Map<String, LedgerRow> table(String name) =>
      tables.putIfAbsent(name, () => <String, LedgerRow>{});

  Iterable<LedgerRow> rows(String name) => table(name).values;

  /// The rows a screen shows: everything not tombstoned.
  List<Row> visible(String name) => <Row>[
    for (final LedgerRow r in table(name).values)
      if (tombstones[name]?[r.key] == null && r.row['deleted_at'] == null)
        r.row,
  ];

  LedgerRow? byId(String name, String key) => table(name)[key];

  bool isPending(String name, String key) => byId(name, key)?.pending ?? false;

  /// File a row under its own identity.
  LedgerRow put(String name, Row row, {int rev = 0, bool pending = false}) {
    final String key = rowKey(name, row);
    final LedgerRow held = LedgerRow(
      Row.from(row),
      key: key,
      rev: rev,
      pending: pending,
    );
    table(name)[key] = held;
    return held;
  }

  void rememberTombstone(String name, String key, int rev) {
    final Map<String, int> t = tombstones.putIfAbsent(
      name,
      () => <String, int>{},
    );
    if ((t[key] ?? -1) < rev) t[key] = rev;
  }
}
