/// Pull, push, and what happens when two devices disagree.
///
/// The rules, in the order they matter:
///
/// 1. A screen never waits for the network. A save changes the ledger and
///    appends one operation; the network is somebody else's problem.
/// 2. A write names one row and the revision it read. There is no call that
///    sends a whole ledger, so a stale phone cannot replace one.
/// 3. A pull never overwrites a row that still has an operation in the outbox.
/// 4. A tombstone outlives the row: a stale server copy cannot bring a deleted
///    row back, and neither can a stale phone.
///
/// Every row is named by [rowKey], never by `row['id']`: a budget has no id, and
/// a bill period's identity is a pair. Assuming an id put both tables under the
/// key `null` and kept only the last row of each.
library;

import 'ledger.dart';
import 'supabase.dart';
import 'remote.dart';

/// Tables the app syncs, in the order a first pull should fetch them, so a
/// category exists before the entries that point at it.
const List<String> kSyncedTables = <String>[
  'profiles',
  'accounts',
  'categories',
  'bills',
  'entries',
  'bill_periods',
  'installments',
  'installment_payments',
  'budgets',
  'goals',
];

/// How long the pull reaches back past the watermark. `updated_at` is the
/// transaction's start time, so a transaction that began before the watermark
/// and committed after it would otherwise be missed. Re-reading a minute is
/// harmless because the merge is by identity.
const Duration kOverlap = Duration(minutes: 1);

/// Retry ladder. Five tries, then the change is parked and the screen says so.
const List<Duration> kBackoff = <Duration>[
  Duration(seconds: 2),
  Duration(seconds: 8),
  Duration(seconds: 30),
  Duration(minutes: 2),
  Duration(minutes: 10),
];

class SyncReport {
  SyncReport({
    this.pushed = 0,
    this.pulled = 0,
    this.conflicts = 0,
    this.parked = 0,
    this.offline = false,
    this.error = '',
  });

  int pushed;
  int pulled;
  int conflicts;
  int parked;
  bool offline;
  String error;

  /// How many rows the database refused during this run. A refusal that was
  /// read once is not announced again on every launch; the sentence stays on
  /// the row, and the screen that asks for a save gets it then.
  int refusedNow = 0;

  bool get ok => error.isEmpty;
}

class SyncEngine {
  SyncEngine({
    required this.ledger,
    required this.remote,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final Ledger ledger;
  final Remote remote;
  final DateTime Function() _clock;

  int _opSeq = 0;

  /// Where a refused write is written down, payload included. The app points
  /// this at the debug log; the engine itself stays plain Dart.
  static void Function(String line)? log;

  // ---------------------------------------------------------------- writes --

  /// A new row. The id is the client's, made before the network is asked
  /// anything, so the row exists on the phone first.
  SyncOp insert(String table, Row row) {
    final String key = rowKey(table, row);

    // The same new row asked for twice before the first attempt has been sent
    // is one row, not two. Two operations carry the same id, the first is
    // written, and the second is refused as a duplicate key on a row this
    // device itself wrote a moment earlier. A fresh account did exactly that
    // while its default tree was being seeded: the pull that runs beside the
    // push put the ledger back to empty, the seed ran again over rows that
    // were still in the outbox, and the account's first sync spent its time
    // collecting conflicts instead of finishing.
    for (final SyncOp queued in ledger.outbox) {
      if (queued.table != table || queued.rowId != key || queued.parked) {
        continue;
      }
      if (queued.kind == TableOp.insert || queued.kind == TableOp.upsert) {
        queued.row.addAll(row);
        ledger.put(table, queued.row, pending: true);
        return queued;
      }
    }

    ledger.put(table, row, pending: true);
    final SyncOp op = SyncOp(
      id: _nextOpId(),
      table: table,
      kind: TableOp.insert,
      row: Row.from(row),
      match: rowMatch(table, row),
    );
    ledger.outbox.add(op);
    return op;
  }

  /// A change to one row, carrying the revision the device last saw.
  ///
  /// Several edits to the same row before a sync collapse into the one
  /// operation that is already queued. Two separate operations would each name
  /// the same revision, and the second would find the row moved on - which is
  /// not a conflict at all, just two keystrokes.
  SyncOp update(String table, String key, Row patch) {
    final LedgerRow? current = ledger.byId(table, key);
    if (current == null) {
      throw StateError('update of a row the ledger does not hold: $table/$key');
    }
    current.row.addAll(patch);
    current.pending = true;

    for (final SyncOp queued in ledger.outbox) {
      if (queued.table != table || queued.rowId != key || queued.parked)
        continue;
      if (queued.kind == TableOp.update || queued.kind == TableOp.insert) {
        queued.row.addAll(patch);
        return queued;
      }
    }

    final SyncOp op = SyncOp(
      id: _nextOpId(),
      table: table,
      kind: TableOp.update,
      row: Row.from(patch),
      match: rowMatch(table, current.row),
      expectedRev: current.rev,
    );
    ledger.outbox.add(op);
    return op;
  }

  /// Removing a row: a tombstone through an update, never a delete. There is no
  /// delete grant on the database at all.
  SyncOp remove(String table, String key) {
    final LedgerRow? current = ledger.byId(table, key);
    if (current == null) {
      throw StateError('remove of a row the ledger does not hold: $table/$key');
    }
    ledger.rememberTombstone(table, key, current.rev + 1);
    return update(table, key, <String, dynamic>{
      'deleted_at': _clock().toUtc().toIso8601String(),
    });
  }

  /// Insert or update on a key. Used for a bill period, whose identity is the
  /// pair (bill_id, period), and for a budget, whose identity is the category.
  SyncOp upsert(String table, Row row, {required String onConflict}) {
    final String key = rowKey(table, row);
    final LedgerRow? known = ledger.byId(table, key);

    // A second change before the first one is sent is one operation, not two:
    // two would each name a revision the other invalidates, and the second
    // would come back as a conflict that is really just two keystrokes.
    for (final SyncOp queued in ledger.outbox) {
      if (queued.table != table || queued.rowId != key || queued.parked)
        continue;
      if (queued.kind == TableOp.insert ||
          queued.kind == TableOp.update ||
          queued.kind == TableOp.upsert) {
        queued.row.addAll(row);
        ledger.put(table, row, rev: known?.rev ?? 0);
        return queued;
      }
    }

    // A row the ledger already holds is an update that carries its revision.
    // Sending it as an upsert told the database the row was new and overwrote
    // whatever the account had written since, with no conflict and no word -
    // the second lost revision. Only a row this device has never seen goes up
    // as an upsert, where there is no revision to lose.
    final SyncOp op = SyncOp(
      id: _nextOpId(),
      table: table,
      kind: known == null ? TableOp.upsert : TableOp.update,
      row: Row.from(row),
      match: rowMatch(table, row),
      expectedRev: known?.rev ?? 0,
      onConflict: onConflict,
    );
    ledger.put(table, row, rev: known?.rev ?? 0);
    ledger.outbox.add(op);
    return op;
  }

  String _nextOpId() => 'op-${_clock().microsecondsSinceEpoch}-${_opSeq++}';

  /// Takes a write back, as if it had never been queued.
  ///
  /// Only for a row the account has refused: the same row sent again would be
  /// refused the same way, so keeping it queued is a row that will never exist
  /// sitting in the ledger and on the screen. A row that is merely waiting for
  /// the network is not this.
  void forget(String table, String key) {
    ledger.outbox.removeWhere(
      (SyncOp op) => op.table == table && op.rowId == key,
    );
    ledger.table(table).remove(key);
  }

  // ------------------------------------------------------------------ sync --

  /// Push what is waiting, then pull what changed. Safe to call often; it does
  /// nothing when there is nothing to do.
  Future<SyncReport> sync({bool pull = true}) async {
    final SyncReport report = SyncReport();
    // A read with no session is not an account with nothing in it: the rows
    // come back empty because the policies filtered all of them, and an empty
    // list drawn as his ledger is the worst sentence this app can say. It is a
    // failure with a reason instead.
    if (!hasSupabaseSession) {
      report.error = 'no session';
      return report;
    }
    try {
      await _push(report);
      // The save path sends and stops: the row this device just wrote is the
      // only thing it needs, and pulling eight tables behind every movement is
      // what made recording one take a second. A pull still runs on the launch,
      // on pull-to-refresh, and after anything that changed the tree.
      if (pull) await _pull(report);
    } on RemoteUnavailable catch (e) {
      report.offline = true;
      report.error = e.message;
    } on RemoteRejected catch (e) {
      report.error = e.message;
    }
    return report;
  }

  Future<void> _push(SyncReport report) async {
    // A copy: the loop removes from the real list.
    for (final SyncOp op in List<SyncOp>.of(ledger.outbox)) {
      if (op.parked) {
        // A row the database refused stays refused. Saying nothing on the next
        // save is how a refused account looked saved: the first refusal was a
        // toast behind the sheet, and every save after it reported success.
        if (report.error.isEmpty && op.refusal.isNotEmpty) {
          report.error = op.refusal;
        }
        continue;
      }
      final DateTime? due = op.nextAttempt;
      if (due != null && due.isAfter(_clock())) continue;

      try {
        final bool done = await _pushOne(op, report);
        if (done) {
          ledger.outbox.remove(op);
          report.pushed++;
          _settle(op);
        }
      } on RemoteUnavailable {
        _retryLater(op, report);
        rethrow; // stop the run: keep the order, and do not hammer the network
      } on RemoteRejected catch (e) {
        // The server refused it and a retry will not help: park it and say so.
        report.refusedNow++;
        // The table is named in the sentence: "A required field is missing." on
        // its own left him guessing which of the app's tables refused.
        op.parked = true;
        op.refusal = '${op.table}: ${e.message}';
        report.parked++;
        if (report.error.isEmpty) report.error = op.refusal;
        ledger.notices.add(Notice(op.table, op.rowId, 'parked', op.refusal));
      }
    }
  }

  /// True when the operation is finished with: written, or already there.
  Future<bool> _pushOne(SyncOp op, SyncReport report) async {
    switch (op.kind) {
      case TableOp.insert:
        log?.call('insert ${op.table}: ${op.row}');
        Row? written;
        String refused = '';
        String refusedCode = '';
        try {
          written = await remote.insert(op.table, op.row);
        } on RemoteRejected catch (e) {
          // A refused insert is not the end of the road: the row may already be
          // there from an attempt that landed, or the table may take an update
          // where it will not take an add. Both are tried before the refusal is
          // passed on, and the sentence keeps the database's own words.
          refused = e.message;
          refusedCode = e.code;
          final Row? there = await remote.selectOne(op.table, op.match);
          if (there != null) {
            _adopt(op.table, there);
            return true;
          }
          // Only a refusal about permission or identity can be answered by an
          // update. A value the column cannot take - a legacy id in a uuid
          // column, a missing required field - would be refused the same way,
          // and pretending otherwise only delays the sentence.
          const Set<String> retryable = <String>{'42501', '23505'};
          if (retryable.contains(e.code)) {
            written = await remote.upsert(op.table, op.row, 'id');
          }
        }
        if (written != null) {
          _adopt(op.table, written);
          return true;
        }
        // A retried insert whose first attempt landed: the row exists, and that
        // is the outcome we wanted. Adopt what the server holds.
        final Row? existing = await remote.selectOne(op.table, op.match);
        if (existing != null) {
          _adopt(op.table, existing);
          return true;
        }
        if (refused.isNotEmpty) {
          // Said in full: the table, the database's sentence, and the fact that
          // the row is nowhere on the account.
          throw RemoteRejected(
            refusedCode.isEmpty ? 'not-kept' : refusedCode,
            '$refused - and the row is not on the account.',
          );
        }
        // Neither written nor there. Returning false here was silence: the row
        // stayed in the outbox, nothing was said, and the screen reported the
        // save as done. It is a refusal, and it is said.
        throw RemoteRejected(
          'not-kept',
          'The row was not written and is not on the account.',
        );

      case TableOp.update:
        final Row? written = await remote.update(
          op.table,
          op.match,
          op.row,
          op.expectedRev,
        );
        if (written != null) {
          _adopt(op.table, written);
          return true;
        }
        // Nobody to write to: the row moved on. The server's copy wins, and the
        // screen is told what changed.
        final Row? theirs = await remote.selectOne(op.table, op.match);
        report.conflicts++;
        if (theirs == null) {
          // Hidden by the policy or gone: forget it locally, without pretending
          // it was our write.
          ledger.table(op.table).remove(op.rowId);
          ledger.notices.add(
            Notice(
              op.table,
              op.rowId,
              'conflict',
              'This row is no longer on the server.',
            ),
          );
          return true;
        }
        _conflict(op, theirs);
        return true;

      case TableOp.upsert:
        final Row? written = await remote.upsert(
          op.table,
          op.row,
          op.onConflict,
        );
        if (written != null) {
          _adopt(op.table, written);
          return true;
        }
        throw RemoteRejected(
          'not-kept',
          'The row was not written and is not on the account.',
        );
    }
  }

  /// Take the server's version of a row, and tell the screen what was lost.
  void _conflict(SyncOp op, Row theirs) {
    final LedgerRow? mine = ledger.byId(op.table, op.rowId);
    final List<String> changed = <String>[];
    for (final String key in op.row.keys) {
      final String was = '${op.row[key]}';
      final String now = '${theirs[key]}';
      if (was != now) changed.add('$key: $was → $now');
    }
    ledger.put(op.table, theirs, rev: (theirs['rev'] as num?)?.toInt() ?? 0);
    ledger.notices.add(
      Notice(
        op.table,
        op.rowId,
        'conflict',
        changed.isEmpty
            ? 'Updated from your other device.'
            : 'Updated from your other device: ${changed.join(', ')}',
      ),
    );
    mine?.pending = false;
  }

  void _adopt(String table, Row written) {
    final String key = rowKey(table, written);
    final int rev = (written['rev'] as num?)?.toInt() ?? 0;
    ledger.put(table, written, rev: rev);
    // Anything still queued for this row now names the revision the server
    // just gave it: an insert followed by an edit is one row, not a conflict.
    for (final SyncOp queued in ledger.outbox) {
      if (queued.table == table &&
          queued.rowId == key &&
          queued.kind == TableOp.update) {
        queued.expectedRev = rev;
      }
    }
  }

  void _settle(SyncOp op) {
    // A row is still pending if anything else in the queue touches it.
    final bool more = ledger.outbox.any(
      (SyncOp o) => o.rowId == op.rowId && o != op,
    );
    final LedgerRow? row = ledger.byId(op.table, op.rowId);
    if (row != null) row.pending = more;
  }

  void _retryLater(SyncOp op, SyncReport report) {
    op.tries++;
    if (op.tries >= kBackoff.length) {
      op.parked = true;
      report.parked++;
      ledger.notices.add(
        Notice(
          op.table,
          op.rowId,
          'parked',
          'This change has not been saved yet. It will be tried again when you ask.',
        ),
      );
      return;
    }
    op.nextAttempt = _clock().add(kBackoff[op.tries - 1]);
  }

  Future<void> _pull(SyncReport report) async {
    // Eight tables, one round trip each, and they used to be taken one after
    // another: on a phone network that is eight waits end to end, and it is
    // what a first launch after an install spent two and a half seconds on.
    // They are independent reads - the merge is single-threaded Dart, so there
    // is nothing to race - so they go together.
    await Future.wait(<Future<void>>[
      for (final String table in kSyncedTables) _pullOne(table, report),
    ]);
  }

  /// One table's pull, with its own failure contained.
  ///
  /// A table the database will not answer for - a column that is not there, a
  /// table that was never created - must not blind the other seven. Its
  /// sentence is kept for the sync row and the rest of the rows still land.
  Future<void> _pullOne(String table, SyncReport report) async {
    try {
      await _pullTable(table, report);
    } on RemoteUnavailable catch (e) {
      // No signal is the whole phone's answer, not this table's: it is said
      // once, the way the sequential loop said it.
      report.offline = true;
      if (report.error.isEmpty) report.error = e.message;
    } on RemoteRejected catch (e) {
      if (report.error.isEmpty) report.error = '$table: ${e.message}';
    } catch (e) {
      if (report.error.isEmpty) report.error = '$table: $e';
    }
  }

  Future<void> _pullTable(String table, SyncReport report) async {
    final String? mark = ledger.watermarks[table];
    DateTime cursor = mark == null
        ? DateTime.utc(2000)
        : DateTime.parse(mark).toUtc().subtract(kOverlap);
    String newest = mark ?? '';

    // The cursor is a pair, (stamp, id). A page that ends inside a group of
    // rows sharing one `updated_at` - an import writes hundreds in a single
    // statement - must resume inside that group. Paging on the stamp alone
    // left the rest of the group behind and the watermark then skipped it
    // for good: rows missing, no error, nothing to see.
    String? afterId;
    while (true) {
      final List<Row> rows = await remote.selectSince(
        table,
        cursor.toIso8601String(),
        limit: 500,
        sinceId: afterId,
      );
      if (rows.isEmpty) break;
      for (final Row row in rows) {
        _mergeRow(table, row);
        report.pulled++;
        final String stamp = '${row['updated_at'] ?? ''}';
        if (stamp.compareTo(newest) > 0) newest = stamp;
        final DateTime? at = DateTime.tryParse(stamp);
        if (at != null && at.isAfter(cursor)) cursor = at.toUtc();
      }
      if (rows.length < 500) break;
      final Row last = rows.last;
      final String? lastId = last['id'] as String?;
      final String lastStamp = '${last['updated_at'] ?? ''}';
      if (lastId == null) break; // no tie-break available: stop, as before
      final DateTime? lastAt = DateTime.tryParse(lastStamp);
      if (lastAt != null &&
          lastAt.isAtSameMomentAs(cursor) &&
          lastId == afterId) {
        // The remote ignored the tie-break and handed back the same page.
        report.error = '$table: a full page did not advance';
        break;
      }
      if (lastAt == null) break;
      cursor = lastAt.toUtc();
      afterId = lastId;
    }
    if (newest.isNotEmpty) ledger.watermarks[table] = newest;
  }

  void _mergeRow(String table, Row row) {
    final String key = rowKey(table, row);
    final int rev = (row['rev'] as num?)?.toInt() ?? 0;

    // A local change that has not been sent is newer than anything arriving.
    if (ledger.isPending(table, key)) return;

    final int? grave = ledger.tombstones[table]?[key];
    final bool deleted = row['deleted_at'] != null;

    if (deleted) {
      ledger.rememberTombstone(table, key, rev);
      ledger.table(table).remove(key);
      return;
    }
    // A live row that we know was deleted, and not newer than the tombstone:
    // a stale copy. It does not come back.
    if (grave != null && rev <= grave) return;
    // A row that really is newer than its tombstone was written after the
    // deletion, so the deletion is superseded and the row stands.
    if (grave != null) ledger.tombstones[table]!.remove(key);

    ledger.put(table, row, rev: rev);
  }

  // ------------------------------------------------------------------ read --

  /// A row as the screen shows it, or null when it is tombstoned.
  Row? visible(String table, String key) {
    if (ledger.tombstones[table]?[key] != null) return null;
    final Row? row = ledger.byId(table, key)?.row;
    if (row == null || row['deleted_at'] != null) return null;
    return row;
  }

  /// Take the notices, and clear them: each is shown once.
  List<Notice> takeNotices() {
    final List<Notice> out = List<Notice>.of(ledger.notices);
    ledger.notices.clear();
    return out;
  }
}
