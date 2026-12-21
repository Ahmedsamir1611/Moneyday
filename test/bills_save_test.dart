/// A bill he adds is on the account, and it is still there after a relaunch.
///
/// The defect: a bill was written into the phone's document and nowhere else -
/// no row ever reached the account - so the next pull replaced the model with
/// the account's own list and the bill was gone. And the due date was counted
/// in the calendar month that names the period, so a bill due on the 1st fell
/// on 1 December inside a period that runs 25 December - 24 January and read
/// Overdue a month early.
import 'package:flutter/material.dart' hide Row;
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/remote.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync_engine.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/bills_screen.dart';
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

  test('a bill reaches the account, and a relaunch finds it', () async {
    final _Server server = _Server();
    final MoneyStore s = await _signedIn(server);
    await s.upsertBill(_rent());
    await s.afterSave;

    final Row? sent = server.written
        .where((Row r) => '${r['name']}' == 'Rent')
        .firstOrNull;
    expect(sent, isNotNull, reason: 'the bill is a row on the account');
    expect(sent!['due_day'], 1);
    expect(sent['starts_period'], '2026-11');
    expect(sent['ends_period'], '2027-09');

    // What a refresh, a close and an open do: a new store, nothing on the
    // phone, everything from the account.
    final MoneyStore again = await _signedIn(server);
    expect(await again.connectAccount(), isTrue);
    expect(
      again.data.bills.map((Bill b) => b.name),
      contains('Rent'),
      reason: 'the bill is still there after the account answers',
    );
    final Bill back = again.data.bills.firstWhere((Bill b) => b.name == 'Rent');
    expect(back.startMonth, '2026-11');
    expect(back.endMonth, '2027-09');
  });

  test('the due date is inside the period, not inside the month naming it', () {
    final Bill b = _rent();
    expect(b.dueIn('2026-11', startDay: 25), '2026-12-01');
    expect(b.dueIn('2026-12', startDay: 25), '2027-01-01');
    expect(b.dueIn('2027-03', startDay: 25), '2027-04-01');
    // A day that no month holds: 31 in February is the last day of February.
    final Bill end = Bill(id: 'x', name: 'X', amount: 1, day: 31);
    expect(end.dueIn('2027-02', startDay: 1), '2027-02-28');
    expect(end.dueIn('2027-02', startDay: 25), '2027-02-28');
  });

  testWidgets('the bill is Overdue, then Upcoming, then gone', (
    WidgetTester tester,
  ) async {
    // The screen reads the clock, and the case he reported is 21 December.
    final DateTime real = DateTime.now();
    final String today =
        '${real.year}-${real.month.toString().padLeft(2, '0')}-${real.day.toString().padLeft(2, '0')}';
    expect(today, '2026-12-21', reason: 'this case is his own day');

    for (final (String month, bool shown, bool late) in <(String, bool, bool)>[
      ('2026-11', true, true), // 25 Nov - 24 Dec, due 1 Dec: past
      ('2026-12', true, false), // 25 Dec - 24 Jan, due 1 Jan: ahead
      ('2027-03', true, false), // 25 Mar - 24 Apr, due 1 Apr: ahead
      ('2027-09', true, false), // 25 Sep - 24 Oct, due 1 Oct: inside
      ('2027-10', false, false), // after it ended
    ]) {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final MoneyStore store = MoneyStore();
      await store.load();
      store.data = MoneyData(
        settings: Settings(monthStart: 25),
        month: month,
        accounts: <Account>[Account(id: 'hsbc', name: 'HSBC')],
        categories: <Category>[Category(id: 'home', en: 'Home', ar: 'البيت')],
        budgets: <String, double>{},
        goals: <Goal>[],
        bills: <Bill>[_rent()],
        entries: <Entry>[],
      );
      final MoneyStrings t = MoneyStrings('en');

      // A fresh screen each period: the month is the screen's own state, and a
      // reused State would keep the first period's month for every case.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        MaterialApp(
          home: MoneyScope(
            palette: Palette.dark,
            strings: t,
            rtl: false,
            store: store,
            child: Scaffold(
              backgroundColor: Palette.dark.canvas,
              body: BillsScreen(store: store),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        find.text('Rent').evaluate().isNotEmpty,
        shown,
        reason: 'the bill belongs in $month: $shown',
      );
      expect(
        find.text(t.overdue).evaluate().isNotEmpty,
        late,
        reason: 'Overdue in $month: $late',
      );
      if (shown && !late) {
        expect(
          find.text(t.upcoming).evaluate().isNotEmpty,
          true,
          reason: 'a due date that has not come is Upcoming in $month',
        );
      }
    }
  });
}
