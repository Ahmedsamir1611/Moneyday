import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'a signed-in phone with nothing stored opens empty, not on the seed',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        MoneyStore.kSession: 'account',
      });
      final MoneyStore store = MoneyStore();
      await store.load();
      expect(store.data.entries, isEmpty);
      expect(store.data.accounts, isEmpty);
      expect(store.data.bills, isEmpty);
      expect(store.usingDemoData, isFalse);
      expect(
        store.data.categories.length,
        greaterThan(10),
        reason: 'the categories are not demo data',
      );
    },
  );

  test('a seeded blob in a real account is dropped at the launch', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      MoneyStore.kSession: 'account',
      MoneyStore.kDemo: '1',
      MoneyStore.kEntries: jsonEncode(<Map<String, dynamic>>[
        <String, dynamic>{
          'id': 1,
          'date': '2026-12-03',
          'amount': 480,
          'type': 'out',
          'merchant': 'Seed shop',
          'month': '2026-12',
        },
      ]),
      MoneyStore.kAccounts: jsonEncode(<Map<String, dynamic>>[
        <String, dynamic>{'id': 'a1', 'name': 'Cash', 'opening': 9000},
      ]),
    });
    final MoneyStore store = MoneyStore();
    await store.load();
    // Nothing is kept on the phone to fall back to, and nothing needs to be:
    // his rows are on his account, so a seeded blob is dropped at the launch
    // and the line on the home screen says it happened.
    expect(store.data.entries, isEmpty);
    expect(store.data.accounts, isEmpty);
    expect(store.demoCleared, isTrue);
    expect(store.usingDemoData, isFalse);
  });

  test('a rescue copy reads back through the same payload reader', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      MoneyStore.kSession: 'account',
    });
    final MoneyStore store = MoneyStore();
    await store.load();
    expect(store.data.entries, isEmpty);
    // The blob the app itself writes: build it from a store that has data,
    // then read it back into an empty one.
    SharedPreferences.setMockInitialValues(<String, Object>{
      MoneyStore.kSession: 'account',
    });
    final MoneyStore from = MoneyStore();
    await from.load();
    await from.saveAccount(Account(id: 'a1', name: 'HSBC', opening: 1200));
    await from.upsertEntry(
      Entry(
        id: from.nextEntryId(),
        date: '2026-12-04',
        amount: 250,
        type: 'out',
        merchant: 'Coffee',
        month: '2026-12',
        accountId: 'a1',
      ),
    );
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
    expect(
      store.data.entries.length,
      1,
      reason: 'a refused file changes nothing',
    );
  });

  test('guest mode is still the trial', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      MoneyStore.kSession: 'guest',
    });
    final MoneyStore store = MoneyStore();
    await store.load();
    expect(store.session, 'guest');
  });
}
