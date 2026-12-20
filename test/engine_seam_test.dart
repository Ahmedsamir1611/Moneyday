/// Every mutation the screens make already names the row it touched, so the
/// engine can hang off that one seam instead of every method learning about
/// rows.
///
/// What this proves: a new entry reaches the ledger as an insert, an edit to it
/// reaches the ledger as an update carrying the revision the server gave it,
/// and a delete leaves a tombstone. What it does NOT prove: that the app uses
/// the engine for real - it is attached only when a remote exists, and today it
/// does not. The document is still where a save lands.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/ids.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_remote.dart';

MoneyData _doc() => MoneyData(
  settings: Settings(currency: 'EGP', monthStart: 1),
  month: '2026-12',
  accounts: <Account>[
    Account(id: 'egp', name: 'CIB', opening: 10000, currency: 'EGP'),
  ],
  categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
  budgets: <String, double>{},
  goals: <Goal>[],
  bills: <Bill>[],
  entries: <Entry>[],
);

Future<(MoneyStore, Ledger)> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore store = MoneyStore();
  await store.load();
  store.data = _doc();
  final Ledger ledger = Ledger();
  store.attachEngine(SyncEngine(ledger: ledger, remote: FakeRemote()));
  return (store, ledger);
}

Entry _entry(String id) => Entry(
  id: id,
  date: '2026-12-10',
  amount: 200,
  type: 'out',
  categoryId: 'food',
  accountId: 'egp',
  merchant: 'Seif',
  month: '2026-12',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a new entry reaches the ledger as an insert', () async {
    final (MoneyStore store, Ledger ledger) = await _store();
    await store.upsertEntry(_entry('e1'));
    expect(ledger.visible('entries').length, 1);
    expect(ledger.outbox.length, 1);
    expect(ledger.outbox.single.kind, TableOp.insert);
  });

  test('an edit reaches the ledger as an update with its revision', () async {
    final (MoneyStore store, Ledger ledger) = await _store();
    await store.upsertEntry(_entry('e1'));
    // The server answers and gives the row a revision.
    // The ledger is keyed by the id the server knows: a legacy id is mapped to
    // a uuid on its way into a row.
    ledger.put('entries', <String, dynamic>{
      ..._entry('e1').toJson(),
      'id': uuidOf('e1'),
    }, rev: 4);
    ledger.outbox.clear();

    await store.upsertEntry(
      Entry(
        id: 'e1',
        date: '2026-12-10',
        amount: 250,
        type: 'out',
        categoryId: 'food',
        accountId: 'egp',
        merchant: 'Seif',
        month: '2026-12',
      ),
    );
    expect(ledger.outbox.single.kind, TableOp.update);
    expect(ledger.outbox.single.expectedRev, 4);
  });

  test('a delete leaves a tombstone, not a delete', () async {
    final (MoneyStore store, Ledger ledger) = await _store();
    await store.upsertEntry(_entry('e1'));
    ledger.put('entries', <String, dynamic>{
      ..._entry('e1').toJson(),
      'id': uuidOf('e1'),
    }, rev: 2);
    ledger.outbox.clear();

    await store.deleteEntryEverywhere('e1');
    expect(ledger.visible('entries'), isEmpty);
    expect(ledger.tombstones['entries']!.isNotEmpty, isTrue);
  });

  test('with no engine attached a save still works', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    await store.load();
    store.data = _doc();
    await store.upsertEntry(_entry('e9'));
    expect(store.data.entries.length, 1);
  });
}
