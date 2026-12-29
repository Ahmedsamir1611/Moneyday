/// What a delete did, row by row.
///
/// A delete that half works used to read as a delete that worked: the row left
/// the list, the toast said "deleted", and if the account refused that row it
/// was still there and came back on the next pull. These are the shapes that fix
/// was written for.
///
/// The account's answer is given here through the store's own seam
/// (`flushAfterDelete`), because a test has no session to push through: the
/// engine refuses to sync without one, by design. What is proved is the app's
/// side of the answer - what the screen shows and what is left queued once the
/// account has said yes or no to each row.
library;

import 'package:flutter/material.dart' hide Row;
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/ledger.dart' as ld;
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/remote.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A server that keeps rows, so a pull has something to read back.
class _Server implements Remote {
  final Map<String, Map<String, ld.Row>> tables = <String, Map<String, ld.Row>>{};

  @override
  Future<List<ld.Row>> selectSince(String table, String sinceIso,
          {int limit = 500, String? sinceId}) async =>
      <ld.Row>[for (final ld.Row r in (tables[table] ?? <String, ld.Row>{}).values) r];

  @override
  Future<ld.Row?> selectOne(String table, ld.Row match) async =>
      (tables[table] ?? <String, ld.Row>{})['${match['id']}'];

  @override
  Future<ld.Row?> insert(String table, ld.Row row) async {
    final ld.Row stored = <String, dynamic>{...row, 'rev': 1};
    (tables[table] ??= <String, ld.Row>{})[ld.rowKey(table, row)] = stored;
    return stored;
  }

  @override
  Future<ld.Row?> update(String table, ld.Row match, ld.Row patch, int rev) async {
    final Map<String, ld.Row> t = tables[table] ??= <String, ld.Row>{};
    final String key = '${match['id']}';
    final ld.Row base = t[key] ?? <String, dynamic>{};
    final ld.Row stored = <String, dynamic>{...base, ...patch, 'rev': rev + 1};
    t[key] = stored;
    return stored;
  }

  @override
  Future<ld.Row?> upsert(String table, ld.Row row, String onConflict) async =>
      insert(table, row);
}

Future<MoneyStore> _signedIn(_Server server) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kSession: 'account',
    MoneyStore.kToken: 'token',
    MoneyStore.kEmail: 'ahmed@example.com',
  });
  final MoneyStore s = MoneyStore();
  await s.load();
  await s.enterDatabaseMode();
  MoneyStore.pushOverride = () async => null;
  MoneyStore.refreshOverride = () async => null;
  MoneyStore.readProfileOverride = () async => <String, dynamic>{
    'id': 'u1',
    'display_name': 'Ahmed',
  };
  s.engineFactory = (ld.Ledger l) => SyncEngine(ledger: l, remote: server);
  await s.connectAccount();
  await s.saveAccount(
    Account(id: 'a1', name: 'HSBC', currency: 'EGP', kind: 'bank', opening: 50000),
  );
  return s;
}

Future<List<String>> _fill(MoneyStore s, int n) async {
  final List<String> ids = <String>[];
  for (int i = 1; i <= n; i++) {
    final Entry e = Entry(
      id: 'e$i',
      date: '2026-12-${i.toString().padLeft(2, '0')}',
      amount: 10.0 + i,
      type: i.isEven ? 'in' : 'out',
      accountId: 'a1',
      categoryId: s.categoryForName('other'),
      merchant: 'Shop $i',
      month: '2026-12',
      time: '1${i % 10}:0${i % 6}',
    );
    expect(await s.upsertEntry(e), isTrue);
    ids.add(e.id);
  }
  await s.afterSave;
  return ids;
}

/// The account's answer, given here instead of by a network: the tombstones a
/// delete just queued are either taken (the operation goes) or refused (the
/// operation is parked with the database's own sentence), by merchant name.
void _answerLikeTheAccount(MoneyStore s, {Set<String> refuse = const <String>{}}) {
  final ld.Ledger ledger = s.engine!.ledger;
  for (final ld.SyncOp op in List<ld.SyncOp>.of(ledger.outbox)) {
    if (op.table != 'entries') continue;
    final ld.LedgerRow? row = ledger.byId('entries', op.rowId);
    final String merchant = '${row?.row['merchant'] ?? ''}';
    if (refuse.contains(merchant)) {
      op.parked = true;
      op.refusal = 'entries: the account would not take this row';
    } else {
      ledger.outbox.remove(op);
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    MoneyStore.pushOverride = null;
    MoneyStore.refreshOverride = null;
    MoneyStore.readProfileOverride = null;
  });

  test('a refused tombstone does not leave the row looking deleted', () async {
    final MoneyStore s = await _signedIn(_Server());
    final List<String> ids = await _fill(s, 5);
    s.flushAfterDelete = () async =>
        _answerLikeTheAccount(s, refuse: <String>{'Shop 2'});

    final EntryDeleteOutcome outcome = await s.deleteEntriesEverywhere(
      <String>[ids[0], ids[1], ids[2]],
    );
    await s.afterSave;

    expect(outcome.deleted, <String>[ids[0], ids[2]],
        reason: 'the two the account took are the two reported deleted');
    expect(outcome.refused.keys, <String>[ids[1]]);
    expect(outcome.firstRefusal, contains('would not take this row'),
        reason: 'the reason is the account own words');
    expect(s.data.entries.map((Entry e) => e.merchant), contains('Shop 2'),
        reason: 'the row the account kept is back on the screen');
    expect(s.data.entries.map((Entry e) => e.merchant), isNot(contains('Shop 1')));
    expect(
      s.engine!.ledger.outbox.where((ld.SyncOp o) => o.table == 'entries').length,
      0,
      reason: 'a refused row is not tried again behind his back',
    );
    expect(
      s.engine!.ledger.tombstones['entries']?.containsKey(
            ld.rowKey('entries', <String, dynamic>{'id': 'e2'}),
          ) ??
          false,
      isFalse,
      reason: 'no tombstone is left to hide the row on the next read',
    );
  });

  test('and it is still there after the account is read again', () async {
    final MoneyStore s = await _signedIn(_Server());
    final List<String> ids = await _fill(s, 5);
    s.flushAfterDelete = () async =>
        _answerLikeTheAccount(s, refuse: <String>{'Shop 2'});
    await s.deleteEntriesEverywhere(<String>[ids[1]]);
    await s.afterSave;

    await s.reloadAccount();
    expect(s.data.entries.map((Entry e) => e.merchant), contains('Shop 2'),
        reason: 'a refused delete leaves no tombstone behind to hide it later');
  });

  test('a delete the account takes leaves nothing behind', () async {
    final MoneyStore s = await _signedIn(_Server());
    final List<String> ids = await _fill(s, 5);
    s.flushAfterDelete = () async => _answerLikeTheAccount(s);

    final EntryDeleteOutcome outcome = await s.deleteEntriesEverywhere(
      <String>[ids[0], ids[1]],
    );
    await s.afterSave;

    expect(outcome.anyRefused, isFalse);
    expect(outcome.deleted.length, 2);
    expect(s.data.entries.length, 3);
    expect(
      s.engine!.ledger.outbox.where((ld.SyncOp o) => o.table == 'entries').length,
      0,
      reason: 'nothing left waiting',
    );
  });

  test('an id the ledger does not hold gets no tombstone', () async {
    final MoneyStore s = await _signedIn(_Server());
    final List<String> ids = await _fill(s, 3);
    s.flushAfterDelete = () async => _answerLikeTheAccount(s);

    final EntryDeleteOutcome outcome = await s.deleteEntriesEverywhere(
      <String>[ids[0], 'never-existed'],
    );
    await s.afterSave;

    expect(outcome.deleted, <String>[ids[0]]);
    expect(
      s.engine!.ledger.outbox
          .where((ld.SyncOp o) => o.match['id'] == 'never-existed')
          .length,
      0,
      reason: 'a row that is not there is not sent',
    );
  });
}
