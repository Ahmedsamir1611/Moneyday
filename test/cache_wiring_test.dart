/// The store keeps the ledger cache warm, and can come up from it.
///
/// Two directions, both needed before the sync can lean on the cache:
/// every save mirrors the model into rows, and a launch with no document on the
/// device reads those rows back through the same projection the sync uses.
/// The demo seed is deliberately not mirrored - it is not his data, and a cache
/// holding it would be restored as if it were.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/local_cache.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/projection.dart';
import 'package:moneyday/data/ids.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

MoneyData _doc() => MoneyData(
  settings: Settings(currency: 'EGP', monthStart: 1),
  month: '2026-12',
  accounts: <Account>[
    Account(id: 'egp', name: 'CIB', opening: 10000, currency: 'EGP'),
  ],
  categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
  budgets: <String, double>{'food': 2500},
  goals: <Goal>[],
  bills: <Bill>[],
  entries: <Entry>[
    Entry(
      id: 'e1',
      date: '2026-12-05',
      amount: 400,
      type: 'out',
      categoryId: 'food',
      accountId: 'egp',
      merchant: 'Seif',
      month: '2026-12',
    ),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a save writes the ledger cache', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    await store.load();
    store.data = _doc();
    await store.persist();

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('moneyday.v2.entries'), isNotNull);
    final Ledger cached = (await LocalCache.load(prefs)).ledger;
    expect(cached.visible('entries').length, 1);
    expect(cached.visible('accounts').length, 1);
    expect(cached.visible('budgets').length, 1);
  });

  test('a launch with no document comes up from the cache', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final Ledger ledger = Ledger();
    seedLedger(ledger, _doc());
    await LocalCache.save(prefs, ledger);
    // No money-tracker.* keys at all: the document is not on this device.
    expect(prefs.getString('money-tracker.entries.v1'), isNull);

    final MoneyStore store = MoneyStore();
    await store.load();

    expect(store.data.entries.length, 1);
    expect(store.data.entries.single.amount, 400);
    expect(store.data.accounts.single.name, 'CIB');
    // A budget is named by the category id the server knows, which is the
    // mapped uuid of the tree's own name.
    expect(store.data.budgets[uuidOf('food')], 2500);
  });

  test('the demo seed is not written into the cache', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    await store.load();
    store.data = _doc();
    store.usingDemoData = true;
    await store.persist();

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('moneyday.v2.entries'), isNull);
  });
}
