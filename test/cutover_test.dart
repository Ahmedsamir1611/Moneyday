/// The cutover, as far as it exists: a signed-in user's model comes from the
/// database's rows, through the engine, and a guest's never does.
///
/// This is the seam the Supabase switch turns on. It is tested with a fake
/// remote because the rules that matter are the engine's, not the network's:
/// rows go up, rows come down, and the screens read the projection.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/local_cache.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/projection.dart';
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
  budgets: <String, double>{'food': 2000},
  goals: <Goal>[],
  bills: <Bill>[],
  entries: <Entry>[],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'with no session the cutover does nothing and leaves the guest alone',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final MoneyStore store = MoneyStore();
      await store.load();
      store.data = _doc();
      // No factory set: there is no account, so no engine.
      expect(await store.connectAccount(), isFalse);
      expect(store.engine, isNull);
      expect(store.data.accounts.length, 1, reason: 'guest data is untouched');
    },
  );

  test('a signed-in user reads the database, not the document', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    await store.load();
    store.data = _doc();

    // The database holds one account with a different name and one entry.
    final FakeRemote remote = FakeRemote();
    remote.put('accounts', <String, dynamic>{
      'id': 'egp',
      'name': 'CIB from the server',
      'opening': 1234,
      'currency': 'EGP',
      'kind': 'bank',
    });
    remote.put('entries', <String, dynamic>{
      'id': 'srv-1',
      'occurred_on': '2026-12-02',
      'kind': 'out',
      'amount': 99,
      'account_id': 'egp',
      'merchant': 'From the server',
    });
    remote.put('categories', <String, dynamic>{
      'id': 'food',
      'en': 'Food',
      'ar': 'الأكل',
    });

    store.engineFactory = (Ledger l) => SyncEngine(ledger: l, remote: remote);
    expect(await store.connectAccount(), isTrue);
    expect(store.engine, isNotNull);
    // The screens now show what the database holds, through the projection.
    expect(
      store.data.accounts.any((Account a) => a.name == 'CIB from the server'),
      isTrue,
    );
    expect(store.data.entries.length, 1);
    expect(store.data.entries.single.merchant, 'From the server');
  });

  _onePathOnly();
  _enterDatabase();

  test('the cache is what a signed-in launch starts from', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final Ledger cached = Ledger();
    seedLedger(cached, _doc());
    await LocalCache.save(prefs, cached);

    final MoneyStore store = MoneyStore();
    await store.load();
    store.engineFactory = (Ledger l) =>
        SyncEngine(ledger: l, remote: FakeRemote());
    await store.connectAccount();
    expect(store.ledgerCache, isNotNull);
    expect(store.data.accounts.length, 1);
  });
}

/// The two persistence paths cannot run together.
///
/// Two ledgers on one screen is how this project lost data before. In database
/// mode the old document path stands down completely: it is not read, not
/// written, and not scheduled.
void _onePathOnly() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('in database mode the document is neither read nor written', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    await store.load();
    store.data = _doc();
    store.databaseMode = true;

    // Pull-to-refresh on the database asks the engine, never the document, so
    // a second copy cannot reach the screen.
    expect(await store.refreshFromAccount(), isNotNull);
    // And a save does not write the blob, even with a token present.
    store.accountToken = 'a-token-that-should-not-be-used';
    expect(await store.pushToAccount(), isNull);
  });

  test('outside database mode the document path is unchanged', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    await store.load();
    store.data = _doc();
    expect(store.databaseMode, isFalse);
    // No token: the guest path, which returns immediately and touches nothing.
    expect(await store.pushToAccount(), isNull);
    // And with no database behind it, a refresh has nothing to read.
    expect(await store.refreshFromAccount(), isNotNull);
  });
}

/// Entering the database is a state change, and it invents nothing.
void _enterDatabase() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('entering the database marks the session and keeps no token', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    await store.load();
    store.data = _doc();
    store.accountToken = 'old-server-token';

    await store.enterDatabaseMode();

    expect(store.databaseMode, isTrue);
    expect(store.session, 'account', reason: 'the app opens as an account');
    expect(
      store.accountToken,
      isEmpty,
      reason:
          'no token is invented: the old server is not spoken to in this mode',
    );
    expect(await store.pushToAccount(), isNull);
  });

  test('signing out leaves database mode behind with the session', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    await store.load();
    store.data = _doc();
    await store.enterDatabaseMode();
    await store.signOut();
    expect(store.databaseMode, isFalse);
    expect(store.session, isEmpty);
  });
}
