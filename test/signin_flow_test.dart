import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/local_cache.dart';
import 'package:moneyday/data/remote.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _R implements Remote {
  @override
  Future<List<Row>> selectSince(String t, String s, {int limit = 500}) async =>
      <Row>[];
  @override
  Future<Row?> selectOne(String t, Row m) async => null;
  @override
  Future<Row?> insert(String t, Row r) async => r;
  @override
  Future<Row?> update(String t, Row m, Row p, int rev) async => null;
  @override
  Future<Row?> upsert(String t, Row r, String c) async => r;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a phone with only a cache and no owner opens the account', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      MoneyStore.kSession: '',
    });
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final Ledger l = Ledger();
    l.put('entries', <String, dynamic>{
      'id': 'e1',
      'occurred_on': '2026-12-10',
      'amount': 100,
      'kind': 'out',
    });
    await LocalCache.save(prefs, l);

    final MoneyStore store = MoneyStore();
    await store.load();
    store.accountEmail = 'ahmed@example.com';
    store.engineFactory = (Ledger x) => SyncEngine(ledger: x, remote: _R());
    await store.enterDatabaseMode();
    final bool ok = await store.connectAccount();
    expect(ok, isTrue);
    // The other account's rows are set aside, and the app is open.
    expect(store.loaded, isTrue);
    expect(store.data.entries, isEmpty);
    expect(
      prefs.getKeys().where(
        (String k) => k.startsWith('money-tracker.stash.v1.'),
      ),
      isNotEmpty,
    );
  });

  test('a phone whose cache holds nothing adopts the account', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      MoneyStore.kSession: '',
    });
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setInt(LocalCache.kSchema, LocalCache.schema);
    final MoneyStore store = MoneyStore();
    await store.load();
    store.accountEmail = 'ahmed@example.com';
    store.engineFactory = (Ledger x) => SyncEngine(ledger: x, remote: _R());
    await store.enterDatabaseMode();
    final bool ok = await store.connectAccount();
    expect(ok, isTrue);
    expect(store.loaded, isTrue);
    expect(
      prefs.getKeys().where(
        (String k) => k.startsWith('money-tracker.stash.v1.'),
      ),
      isEmpty,
      reason: 'an empty cache is not another account\'s data',
    );
  });

  test('a phone with data and no owner opens the account', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      MoneyStore.kSession: '',
      MoneyStore.kSettings: jsonEncode(<String, dynamic>{'lang': 'en'}),
      MoneyStore.kEntries: jsonEncode(<dynamic>[]),
    });
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final Ledger l = Ledger();
    l.put('entries', <String, dynamic>{
      'id': 'e1',
      'occurred_on': '2026-12-10',
      'amount': 100,
      'kind': 'out',
    });
    await LocalCache.save(prefs, l);

    final MoneyStore store = MoneyStore();
    await store.load();
    store.accountEmail = 'ahmed@example.com';
    store.engineFactory = (Ledger x) => SyncEngine(ledger: x, remote: _R());
    await store.enterDatabaseMode();
    final bool ok = await store.connectAccount();
    expect(ok, isTrue);
    expect(store.data.entries, isEmpty);
  });
}
