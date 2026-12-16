import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a signed-in phone with nothing stored opens empty, not on the seed', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{MoneyStore.kSession: 'account'});
    final MoneyStore store = MoneyStore();
    await store.load();
    expect(store.data.entries, isEmpty);
    expect(store.data.accounts, isEmpty);
    expect(store.data.bills, isEmpty);
    expect(store.usingDemoData, isFalse);
    expect(store.data.categories.length, greaterThan(10), reason: 'the categories are not demo data');
  });

  test('with no rescue copy the sample rows stay, and he clears them himself', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      MoneyStore.kSession: 'account',
      MoneyStore.kDemo: '1',
      MoneyStore.kEntries: jsonEncode(<Map<String, dynamic>>[
        <String, dynamic>{'id': 1, 'date': '2026-12-03', 'amount': 480, 'type': 'out', 'merchant': 'Seed shop', 'month': '2026-12'},
      ]),
      MoneyStore.kAccounts: jsonEncode(<Map<String, dynamic>>[
        <String, dynamic>{'id': 'a1', 'name': 'Cash', 'opening': 9000},
      ]),
    });
    final MoneyStore store = MoneyStore();
    await store.load();
    // There is no app files directory in a test, so no rescue copy was made.
    expect(store.demoBackupPath, isEmpty);
    expect(store.demoPendingClear, isTrue, reason: 'the screen has to say it');
    expect(store.data.entries, isNotEmpty, reason: 'nothing is discarded without a copy');
    expect(store.demoCleared, isFalse);

    // His button, and only his button, removes them.
    await store.clearSeededNow();
    expect(store.data.entries, isEmpty);
    expect(store.data.accounts, isEmpty);
    expect(store.demoPendingClear, isFalse);
    expect(store.demoCleared, isTrue);
  });

  test('a rescue copy reads back through the same payload reader', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{MoneyStore.kSession: 'account'});
    final MoneyStore store = MoneyStore();
    await store.load();
    expect(store.data.entries, isEmpty);
    // The blob the app itself writes: build it from a store that has data,
    // then read it back into an empty one.
    SharedPreferences.setMockInitialValues(<String, Object>{MoneyStore.kSession: 'account'});
    final MoneyStore from = MoneyStore();
    await from.load();
    await from.saveAccount(Account(id: 'a1', name: 'HSBC', opening: 1200));
    await from.upsertEntry(Entry(
      id: from.nextEntryId(),
      date: '2026-12-04',
      amount: 250,
      type: 'out',
      merchant: 'Coffee',
      month: '2026-12',
      accountId: 'a1',
    ));
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String blob = jsonEncode(<String, dynamic>{
      'settings': jsonDecode(prefs.getString(MoneyStore.kSettings) ?? '{}'),
      'accounts': jsonDecode(prefs.getString(MoneyStore.kAccounts) ?? '[]'),
      'entries': jsonDecode(prefs.getString(MoneyStore.kEntries) ?? '[]'),
    });
    final String? bad = await store.restoreBackupPayload(blob);
    expect(bad, isNull);
    expect(store.data.entries.length, 1);
    expect(store.data.entries.single.merchant, 'Coffee');
    expect(store.data.accounts.single.name, 'HSBC');

    // A file that is not one of ours is refused rather than half-read.
    expect(await store.restoreBackupPayload('{"nope":1}'), isNotNull);
    expect(await store.restoreBackupPayload('not json'), isNotNull);
    expect(store.data.entries.length, 1, reason: 'a refused file changes nothing');
  });

  test('guest mode is still the trial', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{MoneyStore.kSession: 'guest'});
    final MoneyStore store = MoneyStore();
    await store.load();
    expect(store.session, 'guest');
  });
}
