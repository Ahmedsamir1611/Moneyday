/// What a save costs on the network.
///
/// The tester recorded a movement and waited: the row went up, then the app
/// pulled eight tables, then it pushed and pulled them again before the screen
/// closed. One coffee cost about eighteen round trips.
///
/// The rule these cases hold: the screen is free before the first request, the
/// account hears about the row in one insert, and no table is pulled behind it.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/remote.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Counting implements Remote {
  int inserts = 0;
  int updates = 0;
  int upserts = 0;
  int selects = 0;
  int selectOnes = 0;
  final Map<String, Map<String, Row>> tables = <String, Map<String, Row>>{};

  int get total => inserts + updates + upserts + selects + selectOnes;

  @override
  Future<Row?> insert(String table, Row row) async {
    inserts++;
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
    updates++;
    return <String, dynamic>{...patch, 'rev': expectedRev + 1};
  }

  @override
  Future<Row?> upsert(String table, Row row, String onConflict) async {
    upserts++;
    return <String, dynamic>{...row, 'rev': 1};
  }

  @override
  Future<List<Row>> selectSince(
    String table,
    String sinceIso, {
    int limit = 500, String? sinceId,
  }) async {
    selects++;
    return <Row>[];
  }

  @override
  Future<Row?> selectOne(String table, Row match) async {
    selectOnes++;
    return null;
  }
}

Future<MoneyStore> _signedIn(_Counting server) async {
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

  _slowCases();

  test('the screen is free before the first request, and one insert follows', () async {
    final _Counting server = _Counting();
    final MoneyStore s = await _signedIn(server);
    await s.saveAccount(Account(id: 'a1', name: 'Cash', opening: 130));
    await pumpEventQueue();

    server.inserts = 0;
    server.updates = 0;
    server.upserts = 0;
    server.selects = 0;
    server.selectOnes = 0;

    await s.upsertEntry(
      Entry(
        id: 'e1',
        date: '2026-12-20',
        amount: 50,
        type: 'out',
        accountId: 'a1',
      ),
    );

    expect(
      server.total,
      0,
      reason: 'nothing on the network before the screen is free',
    );
    expect(
      s.data.entries.map((Entry e) => e.id),
      contains('e1'),
      reason: 'and the row is already on the screen',
    );

    await pumpEventQueue();

    expect(server.inserts, 1, reason: 'one insert for one movement');
    expect(server.selects, 0, reason: 'no month pulled behind the save');
    expect(server.updates, 0, reason: 'and no second write of the same row');
    expect(server.upserts, 0);
  });
}

/// A server that takes its time, so a wait on it shows up as a wait on the
/// screen.
class _Slow implements Remote {
  _Slow(this.delay);
  final Duration delay;
  int calls = 0;
  final Map<String, Map<String, Row>> tables = <String, Map<String, Row>>{};

  Future<void> _wait() async {
    calls++;
    await Future<void>.delayed(delay);
  }

  @override
  Future<Row?> insert(String table, Row row) async {
    await _wait();
    final Row stored = <String, dynamic>{...row, 'rev': 1};
    (tables[table] ??= <String, Row>{})[rowKey(table, row)] = stored;
    return stored;
  }

  @override
  Future<Row?> update(String table, Row match, Row patch, int expectedRev) async {
    await _wait();
    return <String, dynamic>{...patch, 'rev': expectedRev + 1};
  }

  @override
  Future<Row?> upsert(String table, Row row, String onConflict) async {
    await _wait();
    return <String, dynamic>{...row, 'rev': 1};
  }

  @override
  Future<List<Row>> selectSince(String table, String sinceIso, {int limit = 500, String? sinceId}) async {
    await _wait();
    return <Row>[];
  }

  @override
  Future<Row?> selectOne(String table, Row match) async {
    await _wait();
    return null;
  }
}

void _slowCases() {
  test('a movement is on the screen before a slow server is even asked', () async {
    final _Slow server = _Slow(const Duration(milliseconds: 400));
    SharedPreferences.setMockInitialValues(<String, Object>{
      MoneyStore.kSession: 'account',
      MoneyStore.kToken: 'token',
      MoneyStore.kEmail: 'ahmed@example.com',
    });
    final MoneyStore s = MoneyStore();
    await s.load();
    MoneyStore.pushOverride = () async => null;
    MoneyStore.refreshOverride = () async => null;
    MoneyStore.readProfileOverride = () async => <String, dynamic>{'id': 'u1'};
    s.engineFactory = (Ledger l) => SyncEngine(ledger: l, remote: server);
    await s.connectAccount();

    final Stopwatch watch = Stopwatch()..start();
    await s.upsertEntry(
      Entry(
        id: 'e9',
        date: '2026-12-20',
        amount: 25,
        type: 'out',
        accountId: 'a1',
      ),
    );
    watch.stop();

    expect(
      s.data.entries.map((Entry e) => e.id),
      contains('e9'),
      reason: 'the row is in the list on the frame he saved',
    );
    // The proof is the state, not the stopwatch: the row was on screen while
    // the server still had not been answered. A time bound alone read as a
    // failure whenever the machine was busy running the rest of the suite.
    expect(
      server.tables['entries']?.keys.any((String k) => k.contains('e9')) ??
          false,
      isFalse,
      reason: 'the save waited for the server to answer',
    );
    expect(
      watch.elapsedMilliseconds,
      lessThan(server.delay.inMilliseconds ~/ 2),
      reason: 'a server that takes 400ms cannot make the save take 400ms',
    );
    await pumpEventQueue();
  });

  test('an account is on the screen before a slow server is even asked', () async {
    final _Slow server = _Slow(const Duration(milliseconds: 400));
    SharedPreferences.setMockInitialValues(<String, Object>{
      MoneyStore.kSession: 'account',
      MoneyStore.kToken: 'token',
      MoneyStore.kEmail: 'ahmed@example.com',
    });
    final MoneyStore s = MoneyStore();
    await s.load();
    MoneyStore.pushOverride = () async => null;
    MoneyStore.refreshOverride = () async => null;
    MoneyStore.readProfileOverride = () async => <String, dynamic>{'id': 'u1'};
    s.engineFactory = (Ledger l) => SyncEngine(ledger: l, remote: server);
    await s.connectAccount();

    final Stopwatch watch = Stopwatch()..start();
    await s.saveAccount(Account(id: 'a7', name: 'Wallet', opening: 300));
    watch.stop();

    expect(s.data.accounts.map((Account a) => a.name), contains('Wallet'));
    expect(watch.elapsedMilliseconds, lessThan(50));
    await pumpEventQueue();
  });
}
