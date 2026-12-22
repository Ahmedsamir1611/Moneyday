/// A row with no category is still a row.
///
/// The tester's screen: Analysis in Income mode showed 70 EGP of income and, in
/// the same breath, "No entries in this range yet" under Income by category and
/// Income trends. The row was there; the grouping could not find a bucket for
/// it and drew an empty state instead.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/analysis_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

MoneyData _data({required List<Entry> entries, String month = '2026-12'}) =>
    MoneyData(
      settings: Settings(monthStart: 1, currency: 'EGP'),
      month: month,
      accounts: <Account>[
        Account(id: 'a1', name: 'Cash', kind: 'cash', opening: 0),
        Account(id: 'a2', name: 'QNB', kind: 'bank', opening: 0),
      ],
      categories: <Category>[
        Category(id: 'food', en: 'Food', ar: 'الأكل'),
        Category(id: 'salary', en: 'Salary', ar: 'راتب'),
        Category(id: 'transfer', en: 'Transfer', ar: 'تحويل'),
      ],
      budgets: <String, double>{},
      goals: <Goal>[],
      bills: <Bill>[],
      entries: entries,
    );

Future<MoneyStore> _store(MoneyData data) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  s.data = data;
  return s;
}

Future<void> _pump(WidgetTester tester, MoneyStore store, {bool ar = false}) async {
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: MoneyScope(
        palette: Palette.dark,
        strings: MoneyStrings(ar ? 'ar' : 'en'),
        rtl: ar,
        store: store,
        child: AnalysisScreen(store: store),
      ),
    ),
  );
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

Entry _row({
  required String id,
  required String type,
  required double amount,
  String cat = '',
  String date = '2026-12-05',
  String to = '',
}) => Entry(
  id: id,
  date: date,
  amount: amount,
  type: type,
  categoryId: cat,
  accountId: 'a1',
  toAccountId: to,
  merchant: '',
  month: '2026-12',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('income with no category is counted, not called empty', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store(
      _data(
        entries: <Entry>[
          _row(id: 'i1', type: 'in', amount: 70),
          _row(id: 'o1', type: 'out', amount: 100.5),
        ],
      ),
    );
    await _pump(tester, store);
    final MoneyStrings t = MoneyStrings('en');

    // The switch to income, then the sections that were lying. The tab is the
    // first match: the breakdown now names uncategorised income "Income" too.
    await tester.tap(find.text(t.incomes).first);
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(find.text(t.anEmpty), findsNothing,
        reason: 'there is a 70 income row on this screen');
    // Money with no source named is income, not a category: the row says so.
    expect(find.text(t.incomeOne), findsWidgets);
    expect(find.textContaining(t.otherLabel), findsNothing,
        reason: 'this section is about where money came from, not categories');
  });

  testWidgets('expenses with no category are counted too', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store(
      _data(
        entries: <Entry>[_row(id: 'o1', type: 'out', amount: 55)],
      ),
    );
    await _pump(tester, store);
    final MoneyStrings t = MoneyStrings('en');
    expect(find.text(t.anEmpty), findsNothing);
  });

  testWidgets('money that arrived from outside shows under Transfer', (
    WidgetTester tester,
  ) async {
    // His own case: 70 arrived from someone else. Its category is called
    // Transfer, it is income, and it has to be in the list.
    final MoneyStore store = await _store(
      _data(
        entries: <Entry>[
          _row(id: 'i1', type: 'in', amount: 70, cat: 'transfer'),
        ],
      ),
    );
    await _pump(tester, store);
    final MoneyStrings t = MoneyStrings('en');
    await tester.tap(find.text(t.incomes));
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(find.text(t.anEmpty), findsNothing);
    expect(find.text('Transfer'), findsWidgets);
  });

  testWidgets('a move between his own accounts is left out of the totals', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store(
      _data(
        entries: <Entry>[
          _row(id: 'o1', type: 'out', amount: 30, cat: 'food'),
          _row(id: 'x1', type: 'xfer', amount: 500, cat: 'transfer', to: 'a2'),
        ],
      ),
    );
    await _pump(tester, store);
    final MoneyStrings t = MoneyStrings('en');
    // The transfer is not a category row: it is the same money in two pockets.
    expect(find.text('Transfer'), findsNothing);
    expect(find.text(t.anEmpty), findsNothing);
  });

  testWidgets('a period with no rows is the only empty state', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store(_data(entries: <Entry>[]));
    await _pump(tester, store);
    final MoneyStrings t = MoneyStrings('en');
    expect(find.text(t.anEmpty), findsWidgets);
  });
}
