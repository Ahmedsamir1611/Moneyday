/// Every entity he can save survives a relaunch.
///
/// The defect this guards: a bill was written into the phone's document and
/// nowhere else, so a pull replaced the model and the bill was gone. Each case
/// here saves one entity, waits for the write to land, then builds a brand new
/// store that knows nothing but the account - exactly what a refresh, a close
/// and an open do - and expects the row to come back.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/ids.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/remote.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A database that answers, and remembers what it was given.
class _Server implements Remote {
  final List<Row> written = <Row>[];
  final Map<String, Map<String, Row>> tables = <String, Map<String, Row>>{};

  @override
  Future<List<Row>> selectSince(
    String table,
    String sinceIso, {
    int limit = 500, String? sinceId,
  }) async => <Row>[
    for (final Row r in (tables[table] ?? <String, Row>{}).values) r,
  ];

  @override
  Future<Row?> selectOne(String table, Row match) async {
    for (final Row r in (tables[table] ?? <String, Row>{}).values) {
      bool same = true;
      for (final String k in match.keys) {
        if ('${r[k]}' != '${match[k]}') same = false;
      }
      if (same) return r;
    }
    return null;
  }

  @override
  Future<Row?> insert(String table, Row row) async {
    final Row stored = <String, dynamic>{...row, 'rev': 1};
    written.add(stored);
    (tables[table] ??= <String, Row>{})[rowKey(table, stored)] = stored;
    return stored;
  }

  @override
  Future<Row?> update(
    String table,
    Row match,
    Row patch,
    int expectedRev,
  ) async {
    // A real update is a filter, then a merge: the row it matched keeps its
    // other columns. Storing the patch on its own would lose the id, and a
    // tombstone would read back as an empty row rather than as the row it
    // hides.
    final Map<String, Row> t = tables[table] ??= <String, Row>{};
    final Row filter = match.isNotEmpty
        ? match
        : <String, dynamic>{if (patch['id'] != null) 'id': patch['id']};
    String? at;
    for (final MapEntry<String, Row> e in t.entries) {
      bool same = filter.isNotEmpty;
      for (final String k in filter.keys) {
        if ('${e.value[k]}' != '${filter[k]}') same = false;
      }
      if (same) {
        at = e.key;
        break;
      }
    }
    final Row base = at == null ? <String, dynamic>{} : t[at]!;
    final Row stored = <String, dynamic>{
      ...base,
      ...patch,
      'rev': expectedRev + 1,
    };
    written.add(stored);
    t[at ?? rowKey(table, stored)] = stored;
    return stored;
  }

  @override
  Future<Row?> upsert(String table, Row row, String onConflict) async {
    written.add(row);
    final Row stored = <String, dynamic>{...row, 'rev': 1};
    (tables[table] ??= <String, Row>{})[rowKey(table, row)] = stored;
    return stored;
  }
}

Future<MoneyStore> _signedIn(_Server server) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kSession: 'account',
    MoneyStore.kToken: 'token',
    MoneyStore.kEmail: 'ahmed@example.com',
  });
  final MoneyStore s = MoneyStore();
  await s.load();
  MoneyStore.pushOverride = () async => null;
  MoneyStore.refreshOverride = () async => null;
  MoneyStore.readProfileOverride = () async => <String, dynamic>{
    'id': 'u1',
    'display_name': 'Ahmed',
  };
  s.engineFactory = (Ledger l) => SyncEngine(ledger: l, remote: server);
  await s.connectAccount();
  return s;
}

/// A second store on a phone that has nothing: everything comes from the
/// account.
Future<MoneyStore> _relaunch(_Server server) async {
  final MoneyStore again = await _signedIn(server);
  await again.connectAccount();
  return again;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    MoneyStore.pushOverride = null;
    MoneyStore.refreshOverride = null;
    MoneyStore.readProfileOverride = null;
  });

  test('an account survives a relaunch', () async {
    final _Server server = _Server();
    final MoneyStore s = await _signedIn(server);
    await s.saveAccount(Account(id: 'a1', name: 'Cash', opening: 130));
    await s.afterSave;
    final MoneyStore again = await _relaunch(server);
    expect(again.data.accounts.map((Account a) => a.name), contains('Cash'));
  });

  test('a movement survives a relaunch', () async {
    final _Server server = _Server();
    final MoneyStore s = await _signedIn(server);
    await s.saveAccount(Account(id: 'a1', name: 'Cash', opening: 130));
    await s.upsertEntry(
      Entry(
        id: 'e1',
        date: '2026-12-20',
        amount: 50,
        type: 'out',
        accountId: 'a1',
      ),
    );
    await s.afterSave;
    final MoneyStore again = await _relaunch(server);
    expect(again.data.entries.map((Entry e) => e.id), contains(uuidOf('e1')));
  });

  test('a bill survives a relaunch, with its range', () async {
    final _Server server = _Server();
    final MoneyStore s = await _signedIn(server);
    await s.upsertBill(
      Bill(
        id: 'rent',
        name: 'Rent',
        amount: 3000,
        day: 1,
        startMonth: '2026-11',
        endMonth: '2027-09',
      ),
    );
    await s.afterSave;
    final MoneyStore again = await _relaunch(server);
    final Bill back = again.data.bills.firstWhere((Bill b) => b.name == 'Rent');
    expect(back.startMonth, '2026-11');
    expect(back.endMonth, '2027-09');
  });

  test('a paused bill keeps its range and reaches the account', () async {
    final _Server server = _Server();
    final MoneyStore s = await _signedIn(server);
    await s.upsertBill(
      Bill(
        id: 'rent',
        name: 'Rent',
        amount: 3000,
        day: 1,
        startMonth: '2026-11',
        endMonth: '2027-09',
      ),
    );
    await s.afterSave;
    await s.setBillState('rent', paused: true, skippedMonth: '');
    await s.afterSave;

    final Bill here = s.data.bills.firstWhere((Bill b) => b.name == 'Rent');
    expect(here.paused, isTrue);
    expect(here.startMonth, '2026-11', reason: 'pausing is not a range change');
    expect(here.endMonth, '2027-09');

    final MoneyStore again = await _relaunch(server);
    final Bill back = again.data.bills.firstWhere((Bill b) => b.name == 'Rent');
    expect(back.paused, isTrue, reason: 'the pause reached the account too');
    expect(back.endMonth, '2027-09');
  });

  test('a paid bill reads paid after a relaunch', () async {
    final _Server server = _Server();
    final MoneyStore s = await _signedIn(server);
    await s.saveAccount(Account(id: 'a1', name: 'Cash', opening: 5000));
    await s.upsertBill(
      Bill(id: 'rent', name: 'Rent', amount: 3000, day: 1, accountId: 'a1'),
    );
    await s.afterSave;
    final Entry? paid = await s.payBill(
      s.data.bills.first,
      accountId: 'a1',
      amount: 3000,
      date: '2026-12-21',
    );
    expect(paid, isNotNull);
    await s.afterSave;

    final MoneyStore again = await _relaunch(server);
    final Bill back = again.data.bills.firstWhere((Bill b) => b.name == 'Rent');
    expect(
      again.isBillPaid(back, '2026-12'),
      isTrue,
      reason: 'the payment is a row, and the paid mark is read from it',
    );
  });

  test('a goal survives a relaunch', () async {
    final _Server server = _Server();
    final MoneyStore s = await _signedIn(server);
    await s.saveGoal(Goal(id: 'g1', name: 'Laptop', saved: 500, target: 5000));
    await s.afterSave;
    final MoneyStore again = await _relaunch(server);
    expect(again.data.goals.map((Goal g) => g.name), contains('Laptop'));
  });

  test('a new category survives a relaunch', () async {
    final _Server server = _Server();
    final MoneyStore s = await _signedIn(server);
    final Category? made = await s.addCategory('Zebra test', parent: 'home');
    expect(made, isNotNull);
    await s.afterSave;
    final MoneyStore again = await _relaunch(server);
    expect(
      again.data.categories.map((Category c) => c.en),
      contains('Zebra test'),
      reason: 'a category is a row now, not only part of the document',
    );
  });

  test('a renamed category survives a relaunch', () async {
    final _Server server = _Server();
    final MoneyStore s = await _signedIn(server);
    final Category? made = await s.addCategory('Zebra test', parent: 'home');
    await s.afterSave;
    expect(await s.renameCategory(made!.id, 'Zebra animals'), isTrue);
    await s.afterSave;
    final MoneyStore again = await _relaunch(server);
    expect(
      again.data.categories.map((Category c) => c.en),
      contains('Zebra animals'),
      reason: 'the rename reached the account',
    );
  });

  test('a budget survives a relaunch', () async {
    final _Server server = _Server();
    final MoneyStore s = await _signedIn(server);
    await s.saveBudgets(<String, double>{'home': 1500});
    await s.afterSave;
    final MoneyStore again = await _relaunch(server);
    expect(
      again.data.budgets[uuidOf('home')],
      1500,
      reason: 'a budget is a row keyed by its category, which the account '
          'names by uuid',
    );
  });

  test('a deleted category takes its entries with it, in that order', () async {
    final _Server server = _Server();
    final MoneyStore s = await _signedIn(server);
    await s.saveAccount(Account(id: 'a1', name: 'Cash', opening: 5000));
    final Category? pets = await s.addCategory('Zebra test', parent: 'home');
    final Category? vet = await s.addCategory('Zebra vet', parent: 'home');
    expect(vet, isNotNull);
    await s.upsertEntry(
      Entry(
        id: 'e1',
        date: '2026-12-20',
        amount: 50,
        type: 'out',
        accountId: 'a1',
        categoryId: pets!.id,
      ),
    );
    await s.afterSave;
    final int moved = await s.deleteCategory(pets.id, into: vet!.id);
    expect(moved, 1);
    await s.afterSave;

    final MoneyStore again = await _relaunch(server);
    expect(
      again.data.categories.map((Category c) => c.en),
      isNot(contains('Zebra test')),
    );
    final Entry back = again.data.entries.firstWhere(
      (Entry e) => e.id == uuidOf('e1'),
    );
    expect(
      back.categoryId,
      isNotEmpty,
      reason: 'the entry moved before the category was tombstoned',
    );
  });

  test('a deleted movement stays deleted after a relaunch', () async {
    final _Server server = _Server();
    final MoneyStore s = await _signedIn(server);
    await s.saveAccount(Account(id: 'a1', name: 'Cash', opening: 130));
    await s.upsertEntry(
      Entry(
        id: 'e1',
        date: '2026-12-20',
        amount: 50,
        type: 'out',
        accountId: 'a1',
      ),
    );
    await s.afterSave;
    // The id the screen holds, which is the model's own id: the row's uuid is
    // derived from it when the row is built.
    await s.deleteEntry('e1');
    await s.afterSave;
    final MoneyStore again = await _relaunch(server);
    expect(again.data.entries.map((Entry e) => e.id), isNot(contains(uuidOf('e1'))));
  });
}
