/// A save is on the account before the screen says it is saved.
///
/// The defect: rows went into a queue that lived only in memory, so an app
/// closed a second after a save lost the row - his 130 EGP account was gone
/// after a relaunch while his name and picture (written straight to the row)
/// survived. Every write now goes to the account in the same call.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/remote.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A database that answers, and remembers what it was given.
class _Server implements Remote {
  final List<Row> written = <Row>[];
  final Map<String, Map<String, Row>> tables = <String, Map<String, Row>>{};
  String? refuse;

  @override
  Future<List<Row>> selectSince(
    String table,
    String sinceIso, {
    int limit = 500,
  }) async => <Row>[
    for (final Row r in (tables[table] ?? <String, Row>{}).values) r,
  ];

  @override
  Future<Row?> selectOne(String table, Row match) async {
    final Map<String, Row> t = tables[table] ?? <String, Row>{};
    for (final Row r in t.values) {
      bool same = true;
      for (final String k in match.keys) {
        if ('${r[k]}' != '${match[k]}') same = false;
      }
      if (same) return r;
    }
    return null;
  }

  @override
  Future<Row?> insert(String table, Row row) async {
    if (refuse != null) throw RemoteRejected('42501', refuse!);
    written.add(row);
    final Row stored = <String, dynamic>{...row, 'rev': 1};
    (tables[table] ??= <String, Row>{})[rowKey(table, row)] = stored;
    return stored;
  }

  @override
  Future<Row?> update(
    String table,
    Row match,
    Row patch,
    int expectedRev,
  ) async {
    if (refuse != null) throw RemoteRejected('42501', refuse!);
    written.add(patch);
    final Row stored = <String, dynamic>{...patch, 'rev': expectedRev + 1};
    (tables[table] ??= <String, Row>{})[rowKey(table, match)] = stored;
    return stored;
  }

  @override
  Future<Row?> upsert(String table, Row row, String onConflict) async {
    if (refuse != null) throw RemoteRejected('42501', refuse!);
    written.add(row);
    final Row stored = <String, dynamic>{...row, 'rev': 1};
    (tables[table] ??= <String, Row>{})[rowKey(table, row)] = stored;
    return stored;
  }
}

Future<MoneyStore> _signedIn(_Server server) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kSession: 'account',
    MoneyStore.kToken: 'token',
    MoneyStore.kEmail: 'ahmed@example.com',
  });
  final MoneyStore s = MoneyStore();
  await s.load();
  MoneyStore.pushOverride = () async => null;
  MoneyStore.refreshOverride = () async => null;
  MoneyStore.readProfileOverride = () async => <String, dynamic>{
    'id': 'u1',
    'display_name': 'Ahmed',
  };
  s.engineFactory = (Ledger l) => SyncEngine(ledger: l, remote: server);
  // The account is open: the engine is attached and the rows are the server's.
  await s.connectAccount();
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    MoneyStore.pushOverride = null;
    MoneyStore.refreshOverride = null;
    MoneyStore.readProfileOverride = null;
  });

  test('an account is on the server before the call returns', () async {
    final _Server server = _Server();
    final MoneyStore s = await _signedIn(server);
    await s.saveAccount(Account(id: 'a1', name: 'Cash', opening: 130));

    expect(
      server.written.where((Row r) => r['name'] == 'Cash'),
      isNotEmpty,
      reason: 'the account reached the server in the same call',
    );
  });

  test('a movement is on the server before the call returns', () async {
    final _Server server = _Server();
    final MoneyStore s = await _signedIn(server);
    await s.saveAccount(Account(id: 'a1', name: 'Cash', opening: 130));
    final bool ok = await s.upsertEntry(
      Entry(
        id: 'e1',
        date: '2026-12-20',
        amount: 50,
        type: 'out',
        accountId: 'a1',
      ),
    );

    expect(ok, isTrue);
    expect(
      server.written.where((Row r) => '${r['id']}' == 'e1'),
      isNotEmpty,
      reason: 'the movement reached the server in the same call',
    );
  });

  test(
    'a relaunch from the account finds the account and the movement',
    () async {
      final _Server server = _Server();
      final MoneyStore s = await _signedIn(server);
      await s.saveAccount(Account(id: 'a1', name: 'Cash', opening: 130));
      await s.upsertEntry(
        Entry(
          id: 'e1',
          date: '2026-12-20',
          amount: 50,
          type: 'out',
          accountId: 'a1',
        ),
      );

      // What a closed and reopened app does: a new store, nothing on the phone,
      // everything from the account.
      final MoneyStore again = await _signedIn(server);
      final bool ok = await again.connectAccount();
      expect(ok, isTrue);
      expect(
        again.data.accounts.map((Account a) => a.name),
        contains('Cash'),
        reason: 'the account is back',
      );
      expect(
        again.data.entries.map((Entry e) => e.id),
        contains('e1'),
        reason: 'the movement is back',
      );
    },
  );

  test(
    'a refusal is said out loud and the row is not reported saved',
    () async {
      final _Server server = _Server();
      final MoneyStore s = await _signedIn(server);
      await s.saveAccount(Account(id: 'a1', name: 'Cash', opening: 130));
      server.refuse = 'That change is not allowed on this account.';

      final bool ok = await s.upsertEntry(
        Entry(
          id: 'e2',
          date: '2026-12-20',
          amount: 10,
          type: 'out',
          accountId: 'a1',
        ),
      );

      expect(ok, isFalse, reason: 'the screen does not say saved');
      expect(s.lastSyncError, isNotEmpty, reason: 'and it says why');
    },
  );
}
