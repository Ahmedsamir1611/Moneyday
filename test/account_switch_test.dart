/// Two accounts on one phone, which is what أحمد did: he signed in with a
/// second account and saw the first one's money.
///
/// The rule that stops it was written and tested, and never called from the
/// sign-in path. These tests cover the two places that matter now: the launch
/// that reads the cache, and the sign-in that opens the account.

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/account_scope.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/local_cache.dart';
import 'package:moneyday/data/remote.dart';
import 'package:moneyday/data/sync_engine.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _entryRow(String id) => <String, dynamic>{
  'id': id,
  'occurred_on': '2026-12-10',
  'amount': 4650,
  'kind': 'out',
  'account_id': 'a1',
  'category_id': 'groceries',
  'merchant': 'Carrefour',
};

/// A phone that pulled account A's rows and recorded A as their owner, with a
/// session for B about to open on it.
Future<SharedPreferences> _phoneHoldingA({required String session}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kSession: session,
    MoneyStore.kEmail: 'b@example.com',
    kDocOwner: 'a@example.com',
  });
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  final Ledger ledger = Ledger();
  ledger.put('entries', _entryRow('e1'));
  ledger.put('entries', _entryRow('e2'));
  await LocalCache.save(prefs, ledger);
  return prefs;
}

/// The account's database as the engine sees it: it holds B's rows and nothing
/// else, and it records every write it is handed, so a row that travelled from
/// the first account can be caught on the way out.
class _FakeRemote implements Remote {
  _FakeRemote(this.rows);

  final Map<String, List<Row>> rows;
  final List<Row> written = <Row>[];

  @override
  Future<List<Row>> selectSince(
    String table,
    String sinceIso, {
    int limit = 500, String? sinceId,
  }) async => rows[table] ?? const <Row>[];

  @override
  Future<Row?> selectOne(String table, Row match) async => null;

  @override
  Future<Row?> insert(String table, Row row) async {
    written.add(row);
    return <String, dynamic>{...row, 'rev': 1};
  }

  @override
  Future<Row?> update(
    String table,
    Row match,
    Row patch,
    int expectedRev,
  ) async {
    written.add(patch);
    return <String, dynamic>{...match, ...patch, 'rev': expectedRev + 1};
  }

  @override
  Future<Row?> upsert(String table, Row row, String onConflict) async {
    written.add(row);
    return <String, dynamic>{...row, 'rev': 1};
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a launch on the second account shows none of the first one\'s rows', () async {
    final SharedPreferences prefs = await _phoneHoldingA(session: 'account');
    final MoneyStore store = MoneyStore();
    await store.load();
    expect(store.data.entries, isEmpty);
    // The ledger on the phone is now the durable copy of what the account has
    // not taken yet, so it is kept rather than cleared - but it is kept under
    // the account that wrote it, and the account opening here is not that one.
    expect(prefs.getString(kDocOwner), 'a@example.com');
    store.accountEmail = 'b@example.com';
    await store.connectAccount();
    expect(
      prefs.getString(LocalCache.keyOf('entries')),
      isNull,
      reason: "another account's rows are set aside, not shown and not pushed",
    );
    expect(store.data.entries, isEmpty);
  });

  test(
    'opening the account clears the other account\'s rows, and keeps none',
    () async {
      final SharedPreferences prefs = await _phoneHoldingA(session: 'account');
      final MoneyStore store = MoneyStore();
      await store.load();
      store.accountEmail = 'b@example.com';
      // No engine in this test: the point is what happened before the sync.
      await store.connectAccount();

      expect(prefs.getString(LocalCache.keyOf('entries')), isNull);
      expect(prefs.getInt(LocalCache.kSchema), isNull);
      expect(prefs.getString(kDocOwner), 'b@example.com');
      // Nothing of the first account's is left on the phone, in any shape: the
      // account itself is where it lives.
      final List<String> left = prefs
          .getKeys()
          .where((String k) => k.contains('a@example.com'))
          .toList();
      expect(left, isEmpty);
      expect(store.data.entries, isEmpty);
    },
  );

  test(
    'the second account ends with its own rows and pushes none of the first\'s',
    () async {
      await _phoneHoldingA(session: 'account');
      final MoneyStore store = MoneyStore();
      await store.load();
      store.accountEmail = 'b@example.com';
      final _FakeRemote remote = _FakeRemote(<String, List<Row>>{
        'entries': <Row>[_entryRow('b1')],
      });
      store.engineFactory = (Ledger l) => SyncEngine(ledger: l, remote: remote);
      final bool ok = await store.connectAccount();

      expect(ok, isTrue);
      expect(store.data.entries.map((dynamic e) => e.id).toList(), <String>[
        'b1',
      ]);
      // The standard tree is seeded for an empty account, so what is written
      // is categories only - never one of the first account's rows.
      expect(
        remote.written.where((Row r) => r.containsKey('occurred_on')),
        isEmpty,
      );
    },
  );

  test('the same account signing in again keeps its rows', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      MoneyStore.kSession: 'account',
      MoneyStore.kEmail: 'a@example.com',
      kDocOwner: 'a@example.com',
    });
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final Ledger ledger = Ledger();
    ledger.put('entries', _entryRow('e1'));
    await LocalCache.save(prefs, ledger);

    final MoneyStore store = MoneyStore();
    await store.load();
    store.accountEmail = 'a@example.com';
    await store.connectAccount();

    // The phone keeps the ledger it wrote: that copy is what makes a save
    // durable when the account refuses it, and the owner stamp is what stops
    // another account from reading it.
    expect(prefs.getString(LocalCache.keyOf('entries')), isNotNull);
    expect(prefs.getString(kDocOwner), 'a@example.com');
    expect(store.loaded, isTrue);
  });
}
