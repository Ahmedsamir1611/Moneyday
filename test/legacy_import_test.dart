/// The copy he keeps has to be usable, or "start empty" is "lose everything".
///
/// The file the app writes before the switch is the old document: the seven
/// keys as JSON. This reads it back - into the database through the engine when
/// the device is on the database, into the app when it is a guest - and refuses
/// anything that is not one of our documents rather than half-importing it.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_remote.dart';

String _copy() => jsonEncode(<String, dynamic>{
  'money-tracker.settings.v1': '{"cur":"EGP","monthStart":1}',
  'money-tracker.accounts.v1':
      '[{"id":"a1","name":"CIB","opening":10000,"cur":"EGP","kind":"bank"}]',
  'money-tracker.categories.v1': '[{"id":"food","en":"Food","ar":"الأكل"}]',
  // The app's own document keys: 'd' date, 'a' amount, 't' type, 'c'
  // category, 'ac' account, 'm' merchant.
  'money-tracker.entries.v1':
      '[{"id":"e1","d":"2026-12-05","a":400,"t":"out","c":"food","ac":"a1","m":"Seif","n":""}]',
  'money-tracker.budgets.v1': '{"food":2500}',
  'money-tracker.goals.v1': '[]',
  'money-tracker.bills.v1': '[]',
});

Future<MoneyStore> _empty() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore store = MoneyStore();
  await store.load();
  return store;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a guest reads the copy back into the app', () async {
    final MoneyStore store = await _empty();
    final int entries = await store.importLegacyDocument(_copy());
    expect(entries, 1);
    expect(store.data.accounts.single.name, 'CIB');
    expect(store.data.entries.single.amount, 400);
    expect(store.data.budgets['food'], 2500);
  });

  test('on the database the copy goes in through the engine', () async {
    final MoneyStore store = await _empty();
    final FakeRemote remote = FakeRemote();
    final Ledger ledger = Ledger();
    store.databaseMode = true;
    store.attachEngine(SyncEngine(ledger: ledger, remote: remote));

    final int entries = await store.importLegacyDocument(_copy());
    expect(entries, 1);
    // The rows reached the remote, not a second local copy.
    expect(remote.store['entries']!.length, 1);
    expect(remote.store['accounts']!.length, 1);
    expect(remote.store['budgets']!.length, 1);
    // And the screens read the projection of what landed.
    expect(store.data.entries.single.merchant, 'Seif');
  });

  test('something that is not one of our documents is refused whole', () async {
    final MoneyStore store = await _empty();
    expect(await store.importLegacyDocument('not json at all'), -1);
    expect(await store.importLegacyDocument('{"other":"thing"}'), -1);
    expect(store.data.entries, isEmpty);
    expect(store.data.accounts, isEmpty);
  });
}
