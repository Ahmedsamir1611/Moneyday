/// An account that opens empty starts on the standard tree, as rows the server
/// will accept.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/ids.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/remote.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync_engine.dart';
import 'package:moneyday/data/taxonomy.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Quiet implements Remote {
  _Quiet();
  final List<Row> inserted = <Row>[];

  @override
  Future<List<Row>> selectSince(String t, String s, {int limit = 500, String? sinceId}) async =>
      <Row>[];
  @override
  Future<Row?> selectOne(String t, Row m) async => null;
  @override
  Future<Row?> insert(String t, Row r) async {
    inserted.add(r);
    return <String, dynamic>{...r, 'rev': 1};
  }

  @override
  Future<Row?> update(String t, Row m, Row p, int rev) async => null;
  @override
  Future<Row?> upsert(String t, Row r, String c) async => r;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('an empty account gets the standard tree, with uuid ids', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      MoneyStore.kSession: 'account',
      MoneyStore.kEmail: 'ahmed@example.com',
    });
    final MoneyStore store = MoneyStore();
    await store.load();
    store.accountEmail = 'ahmed@example.com';
    final _Quiet remote = _Quiet();
    store.engineFactory = (Ledger l) => SyncEngine(ledger: l, remote: remote);
    await store.enterDatabaseMode();
    await store.connectAccount();

    expect(store.data.categories.length, kCategoryTree.length);
    for (final dynamic c in store.data.categories) {
      expect(isUuid(c.id), isTrue, reason: 'the column is a uuid');
    }
    // Parents first, and every child points at a parent that exists.
    final Set<String> ids = store.data.categories
        .map((dynamic c) => c.id as String)
        .toSet();
    for (final dynamic c in store.data.categories) {
      final String group = c.group as String;
      if (group.isNotEmpty) expect(ids.contains(group), isTrue);
    }
  });

  test('an account that already has categories is left alone', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      MoneyStore.kSession: 'account',
      MoneyStore.kEmail: 'ahmed@example.com',
    });
    final MoneyStore store = MoneyStore();
    await store.load();
    store.accountEmail = 'ahmed@example.com';
    store.engineFactory = (Ledger l) => SyncEngine(ledger: l, remote: _Quiet());
    await store.enterDatabaseMode();
    // The server already has his own categories.
    final Ledger warm = Ledger();
    warm.put('categories', <String, dynamic>{
      'id': '11111111-1111-4111-8111-111111111111',
      'name_en': 'Mine',
      'name_ar': 'بتاعي',
    });
    store.ledgerCache = warm;
    await store.connectAccount();
    expect(store.data.categories, hasLength(1));
    expect(store.data.categories.single.en, 'Mine');
  });

  test(
    'a tree planted by an older build is not copied beside itself',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        MoneyStore.kSession: 'account',
        MoneyStore.kEmail: 'ahmed@example.com',
      });
      final MoneyStore store = MoneyStore();
      await store.load();
      store.accountEmail = 'ahmed@example.com';
      final _Quiet remote = _Quiet();
      store.engineFactory = (Ledger l) => SyncEngine(ledger: l, remote: remote);
      await store.enterDatabaseMode();
      // The standard tree as 0.2.2 planted it: right names, random ids.
      final Ledger warm = Ledger();
      for (final CatSeed seed in kCategoryTree) {
        warm.put('categories', <String, dynamic>{
          'id': newId(),
          'name_en': seed.en,
          'name_ar': seed.ar,
          'parent_id': null,
        });
      }
      store.ledgerCache = warm;
      await store.connectAccount();

      expect(
        remote.inserted.where((Row r) => r['name_en'] == 'Food').length,
        0,
        reason: 'the account already has a Food category',
      );
      expect(store.data.categories.length, kCategoryTree.length);
    },
  );
}
