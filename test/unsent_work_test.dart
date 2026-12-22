/// A write that never reached the server, and what the app does about it.
///
/// أحمد added a 500 EGP account, the row said "not on the server yet", and it
/// was still there when he signed out. The server had refused it, nothing said
/// so, and the next sign-in set the phone's cache aside - with the write in it.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/account_scope.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/local_cache.dart';
import 'package:moneyday/data/remote.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A server that refuses every write, the way the real one did.
class _Refusing implements Remote {
  int attempts = 0;

  @override
  Future<List<Row>> selectSince(String t, String s, {int limit = 500, String? sinceId}) async =>
      <Row>[];
  @override
  Future<Row?> selectOne(String t, Row m) async => null;
  @override
  Future<Row?> insert(String t, Row r) async {
    attempts++;
    throw RemoteRejected('42501', 'new row violates row-level security policy');
  }

  @override
  Future<Row?> update(String t, Row m, Row p, int rev) async =>
      throw RemoteRejected('42501', 'denied');
  @override
  Future<Row?> upsert(String t, Row r, String c) async =>
      throw RemoteRejected('42501', 'denied');
}

Future<MoneyStore> _signedIn(Remote remote) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kSession: 'account',
    MoneyStore.kEmail: 'ahmed@example.com',
    kDocOwner: 'ahmed@example.com',
  });
  final MoneyStore store = MoneyStore();
  await store.load();
  store.accountEmail = 'ahmed@example.com';
  store.engineFactory = (Ledger l) => SyncEngine(ledger: l, remote: remote);
  await store.enterDatabaseMode();
  await store.connectAccount();
  return store;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a refused write is kept and shown, not swallowed', () async {
    final _Refusing remote = _Refusing();
    final MoneyStore store = await _signedIn(remote);
    final Ledger ledger = store.ledgerCache!;
    store.engine!.insert('accounts', <String, dynamic>{
      'id': '11111111-1111-4111-8111-111111111111',
      'name': 'Cash',
      'kind': 'cash',
      'opening': 500,
    });
    await store.pushNow();

    expect(remote.attempts, greaterThan(0), reason: 'it did try');
    // The account row is one of the refused writes; an empty account also
    // seeds the standard category tree, which the same refusal catches.
    expect(store.refusedWrites, greaterThanOrEqualTo(1));
    expect(
      ledger.outbox.any((SyncOp o) => o.table == 'accounts' && o.parked),
      isTrue,
      reason: 'the account row is still in the outbox',
    );
    // The sentence names the table that refused and keeps the database's own
    // words. It is read from lastSyncError, which is what a screen asking about
    // its save gets.
    expect(store.lastSyncError, isNotEmpty, reason: 'the refusal is said');
    expect(
      store.lastSyncError,
      anyOf(contains('accounts:'), contains('categories:')),
      reason: 'and it names the table that refused',
    );
    expect(
      ledger.outbox.where((SyncOp o) => o.table == 'accounts'),
      hasLength(1),
    );
  });

  test('signing out is refused while a write is still waiting', () async {
    final MoneyStore store = await _signedIn(_Refusing());
    store.engine!.insert('accounts', <String, dynamic>{
      'id': '11111111-1111-4111-8111-111111111111',
      'name': 'Cash',
      'kind': 'cash',
      'opening': 500,
    });
    final String? refused = await store.signOut();
    expect(refused, isNotNull);
    expect(store.session, 'account', reason: 'still signed in');
  });

  test('another account cannot open while a write is unsent', () async {
    final MoneyStore store = await _signedIn(_Refusing());
    store.engine!.insert('accounts', <String, dynamic>{
      'id': '11111111-1111-4111-8111-111111111111',
      'name': 'Cash',
      'kind': 'cash',
      'opening': 500,
    });
    await store.pushNow();
    // The queue is written to the phone by every save.
    await LocalCache.save(
      (await SharedPreferences.getInstance()),
      store.ledgerCache!,
    );
    store.accountEmail = 'other@example.com';
    final String? refused = await store.scopeDocumentToAccount();
    expect(refused, isNotNull);
  });

  test('trying again after seeing why asks the server again', () async {
    final _Refusing remote = _Refusing();
    final MoneyStore store = await _signedIn(remote);
    store.engine!.insert('accounts', <String, dynamic>{
      'id': '11111111-1111-4111-8111-111111111111',
      'name': 'Cash',
      'kind': 'cash',
      'opening': 500,
    });
    await store.pushNow();
    final int before = remote.attempts;
    await store.retryParked();
    expect(remote.attempts, greaterThan(before));
  });
}
