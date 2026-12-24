/// What a phone holds when the process dies in the middle of a save.
///
/// A save writes the outbox and then the rows. It used to write them the other
/// way round, and a kill in between left the worst possible pair: a row on the
/// phone that the account had never heard of, with no operation left to send it.
/// The row showed on every screen as saved and never left the device.
///
/// So the outbox goes down first, and the state a kill can leave is the one this
/// test pins: an operation in the outbox whose row is not in the cache. That
/// state has to heal itself, because the operation carries the whole row.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/local_cache.dart';
import 'package:moneyday/data/remote.dart';
import 'package:moneyday/data/sync_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeRemote implements Remote {
  final List<Row> written = <Row>[];

  @override
  Future<List<Row>> selectSince(
    String table,
    String sinceIso, {
    int limit = 500,
    String? sinceId,
  }) async => const <Row>[];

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

Row _entry() => <String, dynamic>{
  'id': '11111111-1111-4111-8111-111111111111',
  'occurred_on': '2026-12-24',
  'kind': 'out',
  'amount': 42.5,
  'account_id': '22222222-2222-4222-8222-222222222222',
  'merchant': 'Coffee',
  'source': '',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('an operation with no row in the cache still reaches the account', () async {
    // The state a kill between the two halves leaves: the operation is on disk,
    // the row it belongs to is not.
    final Ledger ledger = Ledger();
    ledger.outbox.add(
      SyncOp(
        id: 'op-1',
        table: 'entries',
        kind: TableOp.insert,
        row: _entry(),
        match: <String, dynamic>{'id': '11111111-1111-4111-8111-111111111111'},
      ),
    );
    expect(
      ledger.byId('entries', '11111111-1111-4111-8111-111111111111'),
      isNull,
    );

    final _FakeRemote remote = _FakeRemote();
    final SyncEngine engine = SyncEngine(ledger: ledger, remote: remote);
    await engine.sync(pull: false);

    expect(remote.written.length, 1);
    expect(remote.written.single['merchant'], 'Coffee');
    expect(ledger.outbox, isEmpty);
    expect(
      ledger.byId('entries', '11111111-1111-4111-8111-111111111111'),
      isNotNull,
      reason: 'the row the operation carried is in the ledger after the push',
    );
  });

  test('the outbox is on disk after a save, with its operation intact', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    final Ledger ledger = Ledger();
    ledger.put('entries', _entry(), pending: true);
    ledger.outbox.add(
      SyncOp(
        id: 'op-2',
        table: 'entries',
        kind: TableOp.insert,
        row: _entry(),
        match: <String, dynamic>{'id': '11111111-1111-4111-8111-111111111111'},
      ),
    );

    await LocalCache.save(prefs, ledger);

    final String? raw = prefs.getString(LocalCache.kOutbox) ??
        prefs.getString(LocalCache.sealedOf(LocalCache.kOutbox));
    expect(raw, isNotNull, reason: 'the operation is written, not only the rows');

    final CacheRead read = await LocalCache.load(prefs);
    expect(read.ledger.outbox.length, 1);
    expect(read.ledger.outbox.single.id, 'op-2');
  });
}
