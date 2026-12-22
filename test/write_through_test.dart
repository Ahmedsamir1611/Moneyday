/// A save is on the account before the screen says it is saved.
///
/// The defect: rows went into a queue that lived only in memory, so an app
/// closed a second after a save lost the row - his 130 EGP account was gone
/// after a relaunch while his name and picture (written straight to the row)
/// survived. Every write now goes to the account in the same call.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/ids.dart';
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
    int limit = 500, String? sinceId,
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

  /// What a table does with a row it will not take: nothing is written and the
  /// database says why.
  String? refuseWith;
  String? refuseTable;

  /// True when the insert answers with no row and writes nothing: a policy that
  /// hides the row, or a write the database dropped.
  bool insertReturnsNothing = false;

  @override
  Future<Row?> insert(String table, Row row) async {
    if (refuseWith != null && (refuseTable == null || refuseTable == table)) {
      throw RemoteRejected('23502', refuseWith!);
    }
    if (insertReturnsNothing) return null;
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

  test('an account is on the phone at once and on the server behind it', () async {
    final _Server server = _Server();
    final MoneyStore s = await _signedIn(server);
    await s.saveAccount(Account(id: 'a1', name: 'Cash', opening: 130));

    expect(
      s.data.accounts.map((Account a) => a.name),
      contains('Cash'),
      reason: 'the account is on the screen the moment he saves it',
    );
    await s.afterSave;
    expect(
      server.written.where((Row r) => r['name'] == 'Cash'),
      isNotEmpty,
      reason: 'and the account reached the server right behind it',
    );
  });

  test('a movement is on the phone at once and on the server behind it', () async {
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

    // The save returns on the row being on the phone: the screen must not wait
    // for the network to say a movement was recorded.
    expect(ok, isTrue);
    expect(
      s.data.entries.map((Entry e) => e.id),
      contains('e1'),
      reason: 'the row is in the list in the same frame',
    );

    // And the account gets it without the screen waiting.
    await pumpEventQueue();
    expect(
      server.written.where((Row r) => '${r['id']}' == uuidOf('e1')),
      isNotEmpty,
      reason: 'the movement reached the account right behind the screen',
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
      await s.afterSave;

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
        contains(uuidOf('e1')),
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

      // The row appears at once. The account's refusal does not delete it: it
      // stays, marked as not on the account, with the reason beside it. A row
      // that disappears is a row he cannot fix, and the money is still at the
      // bank.
      expect(ok, isTrue, reason: 'the phone took the row');
      await pumpEventQueue();
      expect(
        s.data.entries.map((Entry e) => e.id),
        contains('e2'),
        reason: 'a refused row is his row: it stays where he can see it',
      );
      expect(s.rowRefused('entries', 'e2'), isTrue);
      expect(
        s.entryPending('e2'),
        isFalse,
        reason: 'and nothing is pushing it as if it were on its way',
      );
      expect(s.lastSyncError, isNotEmpty, reason: 'and it says why');
      expect(
        s.syncNotice,
        contains('not allowed'),
        reason: 'in the account own words',
      );
    },
  );

  test(
    'a refused account says which table, and is never reported saved',
    () async {
      final _Server server = _Server();
      final MoneyStore s = await _signedIn(server);
      server.refuseWith = 'A required field is missing.';
      server.refuseTable = 'accounts';

      final bool landed = await s.saveAccount(
        Account(id: 'a9', name: 'Cash', opening: 130),
      );
      await s.afterSave;

      expect(landed, isTrue, reason: 'the phone took the row');
      expect(
        s.lastSyncError,
        contains('accounts'),
        reason: 'the table is named',
      );
      expect(s.lastSyncError, contains('A required field is missing.'));
      expect(
        s.data.accounts.map((Account a) => a.id),
        contains('a9'),
        reason: 'a refused account stays, marked, rather than disappearing',
      );
      expect(s.rowRefused('accounts', 'a9'), isTrue);
      expect(
        server.tables['accounts'] ?? <String, Row>{},
        isEmpty,
        reason: 'nothing was written',
      );
    },
  );

  test('a refused row keeps saying so on the next save', () async {
    final _Server server = _Server();
    final MoneyStore s = await _signedIn(server);
    server.refuseWith = 'A required field is missing.';
    server.refuseTable = 'accounts';
    await s.saveAccount(Account(id: 'a9', name: 'Cash', opening: 130));

    // The refusal has been read and the toast is gone. The next save must not
    // report success while the row is still not on the account.
    final bool again = await s.pushNow();

    expect(again, isFalse);
    expect(s.lastSyncError, contains('accounts'));
  });

  test('a row the server did not return is a refusal, not a save', () async {
    final _Server server = _Server();
    final MoneyStore s = await _signedIn(server);
    // The insert answers with nothing and the row is not there either: a
    // hidden row, a policy, a dropped write. It must not read as saved.
    server.insertReturnsNothing = true;

    final bool landed = await s.saveAccount(
      Account(id: 'a9', name: 'Cash', opening: 130),
    );
    await s.afterSave;

    expect(landed, isTrue, reason: 'the phone took the row');
    expect(s.lastSyncError, isNotEmpty);
    expect(s.lastSyncError, contains('accounts'));
  });

  test(
    'every column the accounts table requires is sent with a value',
    () async {
      final _Server server = _Server();
      final MoneyStore s = await _signedIn(server);
      await s.saveAccount(Account(id: 'a1', name: 'Cash', opening: 130));
      await s.afterSave;

      final Row sent = server.written.firstWhere(
        (Row r) => r['name'] == 'Cash',
      );
      for (final String column in <String>[
        'name',
        'kind',
        'opening',
        'credit_limit',
        'grace_days',
        'icon',
        'match_keys',
        'currency',
      ]) {
        expect(sent[column], isNotNull, reason: '$column is NOT NULL');
      }
    },
  );

  test(
    'every column the entries table requires is sent with a value',
    () async {
      final _Server server = _Server();
      final MoneyStore s = await _signedIn(server);
      await s.saveAccount(Account(id: 'a1', name: 'Cash', opening: 130));
      await s.upsertEntry(
        Entry(
          id: 'e3',
          date: '2026-12-20',
          amount: 10,
          type: 'out',
          accountId: 'a1',
        ),
      );

      await pumpEventQueue();
      final Row sent = server.written.firstWhere(
        (Row r) => r['id'] == uuidOf('e3'),
      );
      for (final String column in <String>[
        'occurred_on',
        'kind',
        'amount',
        'account_id',
      ]) {
        expect(sent[column], isNotNull, reason: '$column is NOT NULL');
      }
    },
  );

  test('a parked refusal is not announced again at the next launch', () async {
    final _Server server = _Server();
    final MoneyStore first = await _signedIn(server);
    server.refuseWith = 'new row violates row-level security policy for table "accounts" [42501]';
    server.refuseTable = 'accounts';
    await first.saveAccount(Account(id: 'a1', name: 'Cash', opening: 130));
    await first.afterSave;
    expect(first.syncNotice, isNotEmpty, reason: 'said when it happened');

    // The next launch: the same refused row is still there, and Home must not
    // open under a toast about a save he made yesterday.
    final MoneyStore again = await _signedIn(server);
    await again.connectAccount();

    expect(
      again.syncNotice,
      isEmpty,
      reason: 'nothing is announced before he asks for anything',
    );
    expect(
      again.lastSyncError,
      isEmpty,
      reason: 'and nothing is invented about a save this launch never made',
    );
  });

  test('a refused profile write does not make an account look unsaved', () async {
    final _Server server = _Server();
    final MoneyStore s = await _signedIn(server);
    // The profile's own row refuses the update - the state his account is in.
    // The account insert is a different table and must be judged on its own.
    MoneyStore.saveProfileOverride = (Row patch) async => throw RemoteRejected(
      '42501',
      'new row violates row-level security policy for table "profiles" [42501]',
    );
    // A real profile change, so the profile write actually runs and is refused.
    s.data.settings = s.data.settings.copyWith(theme: 'light');
    s.settingsChanged.add('theme');

    final bool landed = await s.saveAccount(
      Account(id: 'a1', name: 'Cash', opening: 130),
    );
    await s.afterSave;

    expect(landed, isTrue, reason: 'the account itself was taken');
    expect(
      (server.tables['accounts'] ?? <String, Row>{}).isNotEmpty,
      isTrue,
      reason: 'and it is on the server',
    );
    expect(
      s.profileError,
      isNot(contains('accounts')),
      reason: 'a profile refusal never names the ledger tables',
    );
    expect(s.lastSyncError, isEmpty, reason: 'the rows are not at fault');
  });
}
