/// The installments screen, driven the way he drives it: open a plan, pay a
/// month, take it back, then make a new plan from the sheet with the month
/// picked from the picker - and the rows on the account afterwards.
library;

import 'package:flutter/material.dart' hide Row;
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/installment.dart';
import 'package:moneyday/data/ledger.dart' as ld;
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/projection.dart';
import 'package:moneyday/data/remote.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync_engine.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/bills_screen.dart';
import 'package:moneyday/screens/installments_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements Remote {
  final Map<String, Map<String, ld.Row>> tables = <String, Map<String, ld.Row>>{};

  @override
  Future<List<ld.Row>> selectSince(String table, String sinceIso,
          {int limit = 500, String? sinceId}) async =>
      <ld.Row>[for (final ld.Row r in (tables[table] ?? <String, ld.Row>{}).values) r];

  @override
  Future<ld.Row?> selectOne(String table, ld.Row match) async =>
      (tables[table] ?? <String, ld.Row>{})['${match['id']}'];

  @override
  Future<ld.Row?> insert(String table, ld.Row row) async {
    final ld.Row stored = <String, dynamic>{...row, 'rev': 1};
    (tables[table] ??= <String, ld.Row>{})[ld.rowKey(table, row)] = stored;
    return stored;
  }

  @override
  Future<ld.Row?> update(String table, ld.Row match, ld.Row patch, int rev) async {
    final Map<String, ld.Row> t = tables[table] ??= <String, ld.Row>{};
    final String key = ld.rowKey(table, match);
    final ld.Row stored = <String, dynamic>{...?t[key], ...patch, 'rev': rev + 1};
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

Installment _plan() => const Installment(
      id: 'plan1',
      name: 'Laptop',
      total: 36000,
      count: 12,
      firstMonth: '2027-01',
      dueDay: 5,
      accountId: 'a1',
    );

Future<void> _pump(WidgetTester tester, MoneyStore store) async {
  await tester.pumpWidget(
    MaterialApp(
      home: MoneyScope(
        palette: Palette.light,
        strings: const MoneyStrings('en'),
        rtl: false,
        store: store,
        child: InstallmentsScreen(store: store),
      ),
    ),
  );
  // The store keeps its own timers, so the tree is settled by pumping a few
  // frames rather than by waiting for silence that never comes.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    MoneyStore.pushOverride = null;
    MoneyStore.refreshOverride = null;
    MoneyStore.readProfileOverride = null;
  });

  testWidgets('a plan opens, a month is paid and taken back', (WidgetTester tester) async {
    final _Server server = _Server();
    final MoneyStore store = await _signedIn(server);
    await store.saveInstallment(_plan());
    await store.afterSave;

    await _pump(tester, store);

    // The list is his real plan, not a placeholder.
    expect(find.text('Laptop'), findsOneWidget);
    expect(find.textContaining('0 / 12'), findsOneWidget);

    await tester.tap(find.text('Laptop'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // The plan's own sheet: twelve payments, the first one unpaid. A payment
    // row reads as its day and month, so the 5th of January is "5 Jan".
    expect(find.text('5 Jan 2027'), findsOneWidget);
    expect(find.text('5 Dec 2027'), findsOneWidget);

    // Pay the first month by tapping its row.
    await tester.tap(find.text('5 Jan 2027'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(store.data.installments.single.paidMonths, <String>['2027-01']);
    await store.afterSave;
    // The mark is a row, not a flag in the screen's memory: it reads back off
    // the ledger the same way a relaunch would read it.
    expect(
      projectLedger(store.engine!.ledger, settings: store.data.settings)
          .installments
          .single
          .paidMonths,
      <String>['2027-01'],
    );

    // And take it back.
    await tester.tap(find.text('5 Jan 2027'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await store.afterSave;
    expect(store.data.installments.single.paidMonths, isEmpty);
    expect(
      projectLedger(store.engine!.ledger, settings: store.data.settings)
          .installments
          .single
          .paidMonths,
      isEmpty,
    );
  });

  testWidgets('a new plan is typed, its month picked, and it reaches the account',
      (WidgetTester tester) async {
    final _Server server = _Server();
    final MoneyStore store = await _signedIn(server);

    await _pump(tester, store);

    // Nothing yet: the empty state, not a blank page.
    expect(find.textContaining('No installment plans yet'), findsOneWidget);

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    await tester.enterText(find.byType(TextField).at(0), 'Fridge');
    await tester.enterText(find.byType(TextField).at(1), '12000');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // The month is picked from the picker, not typed.
    await tester.tap(find.byIcon(Icons.expand_more_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('March'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await store.afterSave;

    expect(store.data.installments, hasLength(1));
    final Installment made = store.data.installments.single;
    expect(made.name, 'Fridge');
    expect(made.total, 12000);
    expect(made.count, 12);
    expect(made.firstMonth.endsWith('-03'), isTrue);
    expect(made.perPayment, 1000);

    // The plan and its twelve payments are rows, read back off the ledger the
    // way a relaunch reads them.
    final MoneyData back =
        projectLedger(store.engine!.ledger, settings: store.data.settings);
    expect(back.installments, hasLength(1));
    expect(back.installments.single.name, 'Fridge');
    expect(back.installments.single.schedule, hasLength(12));
    expect(back.installments.single.perPayment, 1000);

    // The list now shows it, with its own card.
    expect(find.text('Fridge'), findsOneWidget);
  });
  testWidgets('the Bills row opens the screen the way it opens on his phone',
      (WidgetTester tester) async {
    // The app's own shape: the scope wraps home, and the pushed screen is a
    // route beside home and not under that scope. Reading the scope inside the
    // pushed screen is what drew nothing on his phone; this mounts the same
    // shape and drives it from the row.
    final MoneyStore store = await _signedIn(_Server());
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: MoneyScope(
          palette: Palette.light,
          strings: const MoneyStrings('en'),
          rtl: false,
          store: store,
          child: Scaffold(
            backgroundColor: Palette.light.canvas,
            body: BillsScreen(store: store),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byKey(const ValueKey<String>('installments-entry')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('installments-entry')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // It draws, and it draws the empty state, not a grey page.
    expect(tester.takeException(), isNull);
    expect(find.textContaining('No installment plans yet'), findsOneWidget);
    expect(find.text('Installments'), findsWidgets);
  });
}
