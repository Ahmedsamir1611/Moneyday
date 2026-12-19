/// Two accounts on one phone, which is what أحمد did: he signed in with a
/// second account and saw the first one's money.
///
/// The rule that stops it was written and tested, and never called from the
/// sign-in path. These tests cover the two places that matter now: the launch
/// that reads the cache, and the sign-in that opens the account.
import 'dart:convert';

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
    int limit = 500,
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
    // The rows are still on the phone at this point: nothing is deleted before
    // the copy has been written.
    expect(prefs.getString(LocalCache.keyOf('entries')), isNotNull);
  });

  test(
    'opening the account sets the other account\'s rows aside, whole',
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

      final List<String> stashes = prefs
          .getKeys()
          .where((String k) => k.startsWith(kStashPrefix))
          .toList();
      expect(stashes, hasLength(1));
      final Map<String, dynamic> held =
          jsonDecode(prefs.getString(stashes.single)!) as Map<String, dynamic>;
      final String entries = held[LocalCache.keyOf('entries')] as String;
      expect(entries, contains('e1'));
      expect(entries, contains('e2'));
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
      expect(remote.written, isEmpty);
    },
  );

  group('the copy of another account does not stay forever', () {
    test('a copy past its keep is deleted, a fresh one is not', () {
      final DateTime now = DateTime(2026, 12, 19, 22);
      final List<String> keys = <String>[
        'money-tracker.stash.v1.a@example.com.2026-12-01T10-00-00',
        'money-tracker.stash.v1.a@example.com.2026-12-19T20-00-00',
        'moneyday.v2.entries',
      ];
      expect(stashesToDelete(keys, now: now), <String>[
        'money-tracker.stash.v1.a@example.com.2026-12-01T10-00-00',
      ]);
    });

    test('no more than two are kept, newest first', () {
      final DateTime now = DateTime(2026, 12, 19, 22);
      final List<String> keys = <String>[
        for (int d = 15; d <= 18; d++)
          'money-tracker.stash.v1.b@example.com.2026-12-${d}T10-00-00',
      ];
      final List<String> gone = stashesToDelete(keys, now: now);
      expect(gone, hasLength(2));
      expect(
        gone,
        contains('money-tracker.stash.v1.b@example.com.2026-12-15T10-00-00'),
      );
      expect(
        gone,
        contains('money-tracker.stash.v1.b@example.com.2026-12-16T10-00-00'),
      );
    });

    test('a launch deletes a stale copy from the phone', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        MoneyStore.kSession: '',
        'money-tracker.stash.v1.a@example.com.2026-12-01T10-00-00': '{"x":1}',
        'money-tracker.stash.v1.a@example.com.2026-12-19T20-00-00': '{"x":1}',
      });
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final MoneyStore store = MoneyStore();
      await store.load();
      final List<String> left = prefs
          .getKeys()
          .where((String k) => k.startsWith(kStashPrefix))
          .toList();
      expect(left, hasLength(1));
      expect(left.single, contains('2026-12-19'));
    });
  });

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

    expect(prefs.getString(LocalCache.keyOf('entries')), contains('e1'));
    expect(
      prefs.getKeys().where((String k) => k.startsWith(kStashPrefix)),
      isEmpty,
    );
  });
}
