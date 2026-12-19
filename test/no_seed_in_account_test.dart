/// The sample ledger must never reach an account.
///
/// A build shipped with `demoData()` as the store's starting value. On a fresh
/// install nothing replaced it before sign-in, so the merge sent the seed up
/// into the account document and the phone showed sample numbers as his. These
/// tests hold the three doors shut: the store starts empty, the seed is only
/// built on request, and a sign-in drops it before anything is merged or sent.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/local_cache.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/projection.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a store starts with nothing in it, seed included', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    expect(
      store.data.accounts,
      isEmpty,
      reason: 'no account may exist before he makes one',
    );
    expect(store.data.entries, isEmpty);
    expect(store.data.goals, isEmpty);
    expect(store.data.bills, isEmpty);
    expect(store.usingDemoData, isFalse);

    await store.load();
    expect(store.data.accounts, isEmpty);
    expect(store.data.entries, isEmpty);
    expect(store.usingDemoData, isFalse);
    expect(
      store.data.categories,
      isNotEmpty,
      reason: 'the categories are the taxonomy, not the seed',
    );
  });

  test(
    'the sample ledger is only built when the review path asks for it',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final MoneyStore store = MoneyStore();
      await store.load();
      store.loadDemo();
      expect(store.usingDemoData, isTrue);
      expect(store.data.accounts.map((dynamic a) => a.name), contains('CIB'));
      expect(store.data.goals.single.name, 'New laptop');
    },
  );

  test(
    'a signed-in device shows the database cache, not the old document',
    () async {
      // The device still holds the old document, and it is signed in. What the
      // screen shows is what the last save projected, so the document cannot
      // appear beside the database, and nothing on the phone has to be deleted
      // to make that true.
      SharedPreferences.setMockInitialValues(<String, Object>{
        'money-tracker.entries.v1': '[{"id":"e1","a":1000}]',
        'money-tracker.accounts.v1': '[{"id":"a1","n":"Old document bank"}]',
        'money-tracker.session.v1': 'account',
      });
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      // The cache is written the way a save writes it: through the projection,
      // so the rows are the shapes the screens read.
      final Ledger cache = Ledger();
      seedLedger(
        cache,
        MoneyData(
          settings: Settings(),
          accounts: <Account>[Account(id: 'a9', name: 'From the database')],
          categories: <Category>[],
          budgets: <String, double>{},
          goals: <Goal>[],
          bills: <Bill>[],
          entries: <Entry>[],
        ),
      );
      await LocalCache.save(prefs, cache);

      final MoneyStore store = MoneyStore();
      await store.load();
      expect(
        store.data.accounts.map((Account a) => a.name),
        contains('From the database'),
      );
      expect(
        store.data.accounts.map((Account a) => a.name),
        isNot(contains('Old document bank')),
        reason: 'the document is not the account',
      );
    },
  );

  test('a seed in memory is never pushed, whatever the session says', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    await store.load();
    store.loadDemo();
    store.accountToken = 'a-token';
    // Returns before any request is built: no server is needed to prove it, and
    // a null answer here means nothing was sent.
    expect(await store.pushToAccount(), isNull);
    expect(await store.pushToAccount(<String, dynamic>{}), isNull);
  });
}
