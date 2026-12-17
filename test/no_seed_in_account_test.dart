/// The sample ledger must never reach an account.
///
/// A build shipped with `demoData()` as the store's starting value. On a fresh
/// install nothing replaced it before sign-in, so the merge sent the seed up
/// into the account document and the phone showed sample numbers as his. These
/// tests hold the three doors shut: the store starts empty, the seed is only
/// built on request, and a sign-in drops it before anything is merged or sent.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/api.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a store starts with nothing in it, seed included', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    expect(store.data.accounts, isEmpty, reason: 'no account may exist before he makes one');
    expect(store.data.entries, isEmpty);
    expect(store.data.goals, isEmpty);
    expect(store.data.bills, isEmpty);
    expect(store.usingDemoData, isFalse);

    await store.load();
    expect(store.data.accounts, isEmpty);
    expect(store.data.entries, isEmpty);
    expect(store.usingDemoData, isFalse);
    expect(store.data.categories, isNotEmpty, reason: 'the categories are the taxonomy, not the seed');
  });

  test('the sample ledger is only built when the review path asks for it', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    await store.load();
    store.loadDemo();
    expect(store.usingDemoData, isTrue);
    expect(store.data.accounts.map((dynamic a) => a.name), contains('CIB'));
    expect(store.data.goals.single.name, 'New laptop');
  });

  test('a seed in memory is dropped at sign-in, before the account is read', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    await store.load();
    store.loadDemo();
    expect(store.data.accounts, isNotEmpty);

    // The read is pointed at nothing, so it fails. The point is what the store
    // holds afterwards: the seed is gone either way.
    apiOriginOverride = 'http://127.0.0.1:9';
    store.accountToken = 'a-token';
    final String? error = await store.loadFromAccount();
    apiOriginOverride = '';

    expect(error, isNotNull, reason: 'the read did not answer');
    expect(store.usingDemoData, isFalse);
    expect(store.data.accounts, isEmpty, reason: 'sample accounts must not survive a sign-in');
    expect(store.data.entries, isEmpty);
    expect(store.data.goals, isEmpty);
  });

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
