/// The list after a delete.
///
/// What he reported, twice: a row is deleted and the month comes back with only
/// a part of its rows. The count in the header and the rows under it have to be
/// the month's, before and after the delete, and after the account has been
/// read again.
import 'package:flutter/material.dart' hide Row;
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/activity_screen.dart';
import 'package:moneyday/design/components.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/data/ledger.dart' as ld;
import 'package:moneyday/data/remote.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements Remote {
  final Map<String, Map<String, ld.Row>> tables = <String, Map<String, ld.Row>>{};

  @override
  Future<List<ld.Row>> selectSince(String table, String sinceIso,
          {int limit = 500, String? sinceId}) async =>
      <ld.Row>[for (final ld.Row r in (tables[table] ?? <String, ld.Row>{}).values) r];

  @override
  Future<ld.Row?> selectOne(String table, ld.Row match) async => null;

  @override
  Future<ld.Row?> insert(String table, ld.Row row) async {
    final ld.Row stored = <String, dynamic>{...row, 'rev': 1};
    (tables[table] ??= <String, ld.Row>{})[ld.rowKey(table, row)] = stored;
    return stored;
  }

  @override
  Future<ld.Row?> update(String table, ld.Row match, ld.Row patch, int rev) async {
    final Map<String, ld.Row> t = tables[table] ??= <String, ld.Row>{};
    final String key = '${match['id']}';
    final ld.Row base = t[key] ?? <String, dynamic>{};
    final ld.Row stored = <String, dynamic>{...base, ...patch, 'rev': rev + 1};
    t[key] = stored;
    return stored;
  }

  @override
  Future<ld.Row?> upsert(String table, ld.Row row, String onConflict) async =>
      insert(table, row);
}

Future<MoneyStore> _signedIn(_Server server) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kSession: 'account',
    MoneyStore.kToken: 'token',
    MoneyStore.kEmail: 'ahmed@example.com',
  });
  final MoneyStore s = MoneyStore();
  await s.load();
  // What the app does at launch with a session: the account is the store, and
  // the old document route is not called at all.
  await s.enterDatabaseMode();
  MoneyStore.pushOverride = () async => null;
  MoneyStore.refreshOverride = () async => null;
  MoneyStore.readProfileOverride = () async => <String, dynamic>{
    'id': 'u1',
    'display_name': 'Ahmed',
  };
  s.engineFactory = (ld.Ledger l) => SyncEngine(ledger: l, remote: server);
  await s.connectAccount();
  await s.saveAccount(
    Account(id: 'a1', name: 'HSBC', currency: 'EGP', kind: 'bank', opening: 50000),
  );
  return s;
}

/// A month with twelve rows in it, spread over several days.
Future<List<String>> _fill(MoneyStore s) async {
  final List<String> ids = <String>[];
  for (int i = 1; i <= 12; i++) {
    final Entry e = Entry(
      id: 'e$i',
      date: '2026-12-${i.toString().padLeft(2, '0')}',
      amount: 10.0 + i,
      type: i.isEven ? 'in' : 'out',
      accountId: 'a1',
      categoryId: s.categoryForName('other'),
      merchant: 'Shop $i',
      month: '2026-12',
      time: '1${i % 10}:0${i % 6}',
    );
    expect(await s.upsertEntry(e), isTrue);
    ids.add(e.id);
  }
  await s.afterSave;
  return ids;
}

/// The account's answer, given here instead of by a network: the tombstones a
/// delete just queued are either taken (the operation goes) or refused (the
/// operation is parked with the database's own sentence), by merchant name.
void _answerLikeTheAccount(MoneyStore s, {Set<String> refuse = const <String>{}}) {
  final ld.Ledger ledger = s.engine!.ledger;
  for (final ld.SyncOp op in List<ld.SyncOp>.of(ledger.outbox)) {
    if (op.table != 'entries') continue;
    final ld.LedgerRow? row = ledger.byId('entries', op.rowId);
    final String merchant = '${row?.row['merchant'] ?? ''}';
    if (refuse.contains(merchant)) {
      op.parked = true;
      op.refusal = 'entries: the account would not take this row';
    } else {
      ledger.outbox.remove(op);
    }
  }
}

/// A settle that cannot hang on an animation that never stops.
///
/// The screen shows a saving indicator while a write is in flight, and on a
/// test with no session that indicator keeps turning: `pumpAndSettle` waits for
/// it forever and the check never runs. A sheet opens or closes in far less
/// than these three pumps, which is all these tests need.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    MoneyStore.pushOverride = null;
    MoneyStore.refreshOverride = null;
    MoneyStore.readProfileOverride = null;
  });

  test('deleting one row leaves every other row of the month', () async {
    final MoneyStore s = await _signedIn(_Server());
    final List<String> ids = await _fill(s);
    expect(s.data.entries.length, 12);
    s.data.month = '2026-12';

    final EntryDeleteOutcome outcome = await s.deleteEntriesEverywhere(<String>[ids[3]]);
    await s.afterSave;
    expect(outcome.anyRefused, isFalse);
    expect(s.data.entries.length, 11, reason: 'one row went, eleven stay');
    expect(s.data.entries.map((Entry e) => e.id), isNot(contains(ids[3])));
    for (final String id in ids) {
      if (id == ids[3]) continue;
      expect(
        s.data.entries.map((Entry e) => e.id),
        contains(id),
        reason: 'the month is still whole: $id',
      );
    }
    final List<Entry> inMonth = s.data.entries
        .where((Entry e) => s.data.inPeriod('2026-12', e))
        .toList();
    expect(inMonth.length, 11, reason: 'and the header counts the same eleven');
  });

  test('the month is still whole after the account is read again', () async {
    final _Server server = _Server();
    final MoneyStore s = await _signedIn(server);
    final List<String> ids = await _fill(s);
    await s.deleteEntriesEverywhere(<String>[ids[5]]);
    await s.afterSave;

    // What a pull-to-refresh, or the next launch, does.
    await s.reloadAccount();
    final List<Entry> inMonth = s.data.entries
        .where((Entry e) => s.data.inPeriod('2026-12', e))
        .toList();
    expect(
      inMonth.length,
      11,
      reason: 'reading the account again does not lose the month',
    );
    expect(
      s.data.entries.map((Entry e) => e.id),
      isNot(contains(ids[5])),
      reason: 'and the deleted row stays deleted',
    );
  });

  test('deleting several rows leaves the rest', () async {
    final MoneyStore s = await _signedIn(_Server());
    final List<String> ids = await _fill(s);
    await s.deleteEntriesEverywhere(<String>[ids[0], ids[1], ids[2]]);
    await s.afterSave;
    expect(s.data.entries.length, 9);
    expect(
      s.data.entries.map((Entry e) => e.id).toSet(),
      ids.sublist(3).toSet(),
    );
  });

  testWidgets('the screen draws every row of the month after a delete', (
    WidgetTester tester,
  ) async {
    final MoneyStore s = await _signedIn(_Server());
    await _fill(s);
    s.data.month = '2026-12';
    tester.view.physicalSize = const Size(420, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          color: Colors.black,
          child: AnimatedBuilder(
          animation: s,
          builder: (BuildContext c, Widget? _) => MoneyScope(
            palette: Palette.dark,
            strings: MoneyStrings('en'),
            rtl: false,
            store: s,
            child: ActivityScreen(store: s),
          ),
          ),
        ),
      ),
    );
    await tester.pump();
    final int before = tester.widgetList(find.byType(MoneyRow)).length;
    expect(before, 12, reason: 'the month starts whole');

    // The screen's own delete: long press the row, tap Delete, and let the
    // exit animation finish.
    await tester.longPress(find.byType(MoneyRow).at(4));
    await _settle(tester);
    await tester.tap(find.text(MoneyStrings('en').delete).last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await _settle(tester);
    expect(s.data.entries.length, 11, reason: 'one row went');
    expect(
      tester.widgetList(find.byType(MoneyRow)).length,
      11,
      reason: 'every remaining row of the month is still drawn',
    );
    // The toast the delete raises is on a timer; let it run out so the test
    // does not end with one pending.
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('selecting several rows and deleting them at once keeps the rest', (
    WidgetTester tester,
  ) async {
    final MoneyStore s = await _signedIn(_Server());
    await _fill(s);
    s.data.month = '2026-12';
    tester.view.physicalSize = const Size(420, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          color: Colors.black,
          child: AnimatedBuilder(
            animation: s,
            builder: (BuildContext c, Widget? _) => MoneyScope(
              palette: Palette.dark,
              strings: MoneyStrings('en'),
              rtl: false,
              store: s,
              child: ActivityScreen(store: s),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final MoneyStrings t = MoneyStrings('en');
    // Into selection: long press a row, choose Select, then tick two more.
    await tester.longPress(find.byType(MoneyRow).at(2));
    await _settle(tester);
    await tester.tap(find.text(t.selectRow).last);
    await _settle(tester);
    await tester.tap(find.byType(MoneyRow).at(5));
    await _settle(tester);
    await tester.tap(find.byType(MoneyRow).at(6));
    await _settle(tester);
    // The docked bar's trash.
    await tester.tap(find.byIcon(Icons.delete_outline_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await _settle(tester);
    final int left = s.data.entries.length;
    expect(left, lessThan(12), reason: 'the selected rows went');
    expect(
      tester.widgetList(find.byType(MoneyRow)).length,
      left,
      reason: 'every remaining row of the month is still drawn',
    );
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('select all and delete leaves an empty month, not a partial one', (
    WidgetTester tester,
  ) async {
    final MoneyStore s = await _signedIn(_Server());
    await _fill(s);
    s.data.month = '2026-12';
    tester.view.physicalSize = const Size(420, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          color: Colors.black,
          child: AnimatedBuilder(
            animation: s,
            builder: (BuildContext c, Widget? _) => MoneyScope(
              palette: Palette.dark,
              strings: MoneyStrings('en'),
              rtl: false,
              store: s,
              child: ActivityScreen(store: s),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final MoneyStrings t = MoneyStrings('en');
    await tester.longPress(find.byType(MoneyRow).at(1));
    await _settle(tester);
    // The menu's item enters selection; the bar's own "select all" is only on
    // screen once the menu has closed.
    await tester.tap(find.text(t.selectRow).last);
    await _settle(tester);
    await tester.tap(find.text(t.selectAll));
    await _settle(tester);
    await tester.tap(find.byIcon(Icons.delete_outline_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await _settle(tester);
    expect(s.data.entries, isEmpty, reason: 'every row was selected');
    expect(tester.widgetList(find.byType(MoneyRow)).length, 0);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a delete the account half refuses says so and puts the row back', (
    WidgetTester tester,
  ) async {
    final MoneyStore s = await _signedIn(_Server());
    await _fill(s);
    s.data.month = '2026-12';
    s.flushAfterDelete = () async =>
        _answerLikeTheAccount(s, refuse: <String>{'Shop 6'});
    tester.view.physicalSize = const Size(420, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          color: Colors.black,
          child: AnimatedBuilder(
            animation: s,
            builder: (BuildContext c, Widget? _) => MoneyScope(
              palette: Palette.dark,
              strings: MoneyStrings('en'),
              rtl: false,
              store: s,
              child: ActivityScreen(store: s),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final MoneyStrings t = MoneyStrings('en');
    await tester.longPress(find.byType(MoneyRow).first);
    await _settle(tester);
    await tester.tap(find.text(t.selectRow).last);
    await _settle(tester);
    for (final String shop in <String>['Shop 5', 'Shop 6', 'Shop 7']) {
      await tester.tap(find.textContaining(shop).first);
      await _settle(tester);
    }
    await tester.tap(find.byIcon(Icons.delete_outline_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await _settle(tester);

    expect(
      s.data.entries.map((Entry e) => e.merchant),
      contains('Shop 6'),
      reason: 'the row the account kept is still in the ledger',
    );
    expect(s.data.entries.length, 9, reason: 'three of the four went');
    expect(
      tester.widgetList(find.byType(MoneyRow)).length,
      9,
      reason: 'and the screen draws the row that stayed',
    );
    // The toast pill is drawn by the app's own shell, which this harness does
    // not build: the sentence the delete raises is read from the store.
    expect(
      s.toast,
      contains('Deleted 3 of 4.'),
      reason: 'the toast counts what actually went, and says why',
    );
    expect(
      s.toast,
      contains('would not take this row'),
      reason: 'in the account own words',
    );
    await tester.pump(const Duration(seconds: 5));
  });
}
