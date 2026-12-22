/// The gate Ahmed set after 0.3.55 lost his work: every entity he can change
/// must survive closing the app and opening it again.
///
/// Each case writes through the real store on a signed-in phone, waits for the
/// save, then throws the store away and builds a new one from the same phone
/// and the same account. What comes back is what he would see on the next cold
/// start. A case that passes on an in-memory read and fails here is a save that
/// only ever reached the screen.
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
    int limit = 500,
    String? sinceId,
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
    written.add(patch);
    final Row stored = <String, dynamic>{...patch, 'rev': expectedRev + 1};
    (tables[table] ??= <String, Row>{})[rowKey(table, match)] = stored;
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

/// One launch of the app on a phone that is signed in.
Future<MoneyStore> _launch(_Server server) async {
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

Future<MoneyStore> _phone(_Server server) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kSession: 'account',
    MoneyStore.kToken: 'token',
    MoneyStore.kEmail: 'ahmed@example.com',
  });
  return _launch(server);
}

/// Closing the app and opening it again: a new store on the same phone, the
/// same account behind it, nothing carried over in memory.
Future<MoneyStore> _reopen(_Server server) async {
  final MoneyStore again = MoneyStore();
  await again.load();
  MoneyStore.pushOverride = () async => null;
  MoneyStore.refreshOverride = () async => null;
  MoneyStore.readProfileOverride = () async => <String, dynamic>{
    'id': 'u1',
    'display_name': 'Ahmed',
  };
  again.engineFactory = (Ledger l) => SyncEngine(ledger: l, remote: server);
  await again.connectAccount();
  return again;
}

Entry _coffee({String id = 'e1', double amount = 50}) => Entry(
  id: id,
  date: '2026-12-20',
  amount: amount,
  type: 'out',
  accountId: 'a1',
);

Bill _rent() => Bill(
  id: 'rent',
  name: 'Rent',
  amount: 3000,
  day: 1,
  startMonth: '2026-11',
  endMonth: '2027-09',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    MoneyStore.pushOverride = null;
    MoneyStore.refreshOverride = null;
    MoneyStore.readProfileOverride = null;
  });

  test('an account he adds is there after a cold start', () async {
    final _Server server = _Server();
    final MoneyStore s = await _phone(server);
    await s.saveAccount(Account(id: 'a1', name: 'Cash', opening: 130));
    await s.afterSave;

    final MoneyStore again = await _reopen(server);
    expect(
      again.data.accounts.map((Account a) => a.name),
      contains('Cash'),
      reason: 'the account he made is still there on the next launch',
    );
  });

  test('an entry he adds is there after a cold start', () async {
    final _Server server = _Server();
    final MoneyStore s = await _phone(server);
    await s.saveAccount(Account(id: 'a1', name: 'Cash', opening: 130));
    await s.upsertEntry(_coffee());
    await s.afterSave;

    final MoneyStore again = await _reopen(server);
    expect(
      again.data.entries.map((Entry e) => uuidOf(e.id)),
      contains(uuidOf('e1')),
      reason: 'the movement is on the next launch',
    );
  });

  test('an entry he edits keeps the new amount after a cold start', () async {
    final _Server server = _Server();
    final MoneyStore s = await _phone(server);
    await s.saveAccount(Account(id: 'a1', name: 'Cash', opening: 130));
    await s.upsertEntry(_coffee());
    await s.afterSave;
    await s.upsertEntry(_coffee(amount: 75));
    await s.afterSave;

    final MoneyStore again = await _reopen(server);
    final Entry back = again.data.entries.firstWhere(
      (Entry e) => uuidOf(e.id) == uuidOf('e1'),
    );
    expect(back.amount, 75, reason: 'the edit is what survives, not the first value');
  });

  test('an entry he deletes stays deleted after a cold start', () async {
    final _Server server = _Server();
    final MoneyStore s = await _phone(server);
    await s.saveAccount(Account(id: 'a1', name: 'Cash', opening: 130));
    await s.upsertEntry(_coffee());
    await s.afterSave;
    await s.deleteEntryEverywhere('e1');
    await s.afterSave;

    final MoneyStore again = await _reopen(server);
    expect(
      again.data.entries.map((Entry e) => uuidOf(e.id)),
      isNot(contains(uuidOf('e1'))),
      reason: 'the row he deleted does not come back on the next launch',
    );
  });

  test('a bill marked paid is still paid after a cold start', () async {
    final _Server server = _Server();
    final MoneyStore s = await _phone(server);
    await s.saveAccount(Account(id: 'a1', name: 'Cash', opening: 130));
    await s.upsertBill(_rent());
    await s.afterSave;
    await s.markBillPaid(_rent(), '2026-12');
    await s.afterSave;

    final MoneyStore again = await _reopen(server);
    final Bill back = again.data.bills.firstWhere((Bill b) => b.name == 'Rent');
    expect(
      again.isBillPaid(back, '2026-12'),
      isTrue,
      reason: 'the paid mark survives the launch, or the bill reads unpaid again',
    );
  });

  test('a category he renames keeps the new name after a cold start', () async {
    final _Server server = _Server();
    final MoneyStore s = await _phone(server);
    await s.saveAccount(Account(id: 'a1', name: 'Cash', opening: 130));
    final Category first = s.data.categories.first;
    await s.renameCategory(first.id, 'Coffee and tea');
    await s.afterSave;

    final MoneyStore again = await _reopen(server);
    expect(
      again.data.categories.map((Category c) => c.en),
      contains('Coffee and tea'),
      reason: 'the name he typed is what the next launch reads',
    );
  });

  test('a budget he sets keeps its number after a cold start', () async {
    final _Server server = _Server();
    final MoneyStore s = await _phone(server);
    await s.saveAccount(Account(id: 'a1', name: 'Cash', opening: 130));
    final Category first = s.data.categories.first;
    await s.saveBudgets(<String, double>{first.id: 450});
    await s.afterSave;

    final MoneyStore again = await _reopen(server);
    expect(
      again.data.budgets[first.id],
      450,
      reason: 'the budget is on the next launch, not only on this screen',
    );
  });

  test('a paid bill he unmarks is unpaid on the next launch', () async {
    final _Server server = _Server();
    final MoneyStore s = await _phone(server);
    await s.saveAccount(Account(id: 'a1', name: 'Cash', opening: 130));
    await s.upsertBill(_rent());
    await s.afterSave;
    await s.markBillPaid(_rent(), '2026-12');
    await s.afterSave;
    await s.unpayBill(_rent(), '2026-12');
    await s.afterSave;

    final MoneyStore again = await _reopen(server);
    final Bill back = again.data.bills.firstWhere((Bill b) => b.name == 'Rent');
    expect(
      again.isBillPaid(back, '2026-12'),
      isFalse,
      reason: 'one tap takes it back, and the launch agrees',
    );
  });

  test('marking and unmarking writes no ledger entry', () async {
    final _Server server = _Server();
    final MoneyStore s = await _phone(server);
    await s.saveAccount(Account(id: 'a1', name: 'Cash', opening: 130));
    await s.upsertBill(_rent());
    await s.afterSave;
    final int before = s.data.entries.length;
    await s.markBillPaid(_rent(), '2026-12');
    await s.afterSave;
    await s.unpayBill(_rent(), '2026-12');
    await s.afterSave;

    final MoneyStore again = await _reopen(server);
    expect(
      again.data.entries.length,
      before,
      reason: 'a bill marked paid is a mark, not a movement',
    );
  });
}
