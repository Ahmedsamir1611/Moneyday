/// Analysis said "November 2026" over a 25 Nov - 24 Dec period, and its arrows
/// did nothing. The label now comes from the same period model Home uses, and
/// the arrows move the period the numbers are counted over.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/format.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/components.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/analysis_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

MoneyData _data() => MoneyData(
  settings: Settings(monthStart: 25),
  month: '2026-11',
  accounts: <Account>[Account(id: 'a1', name: 'Cash')],
  categories: <Category>[
    Category(id: 'food', en: 'Food', ar: 'الأكل'),
    Category(id: 'groceries', en: 'Groceries', ar: 'بقالة', group: 'food'),
  ],
  budgets: <String, double>{},
  goals: <Goal>[],
  bills: <Bill>[],
  entries: <Entry>[
    Entry(
      id: '1',
      date: '2026-11-26',
      amount: 100,
      type: 'out',
      categoryId: 'groceries',
      accountId: 'a1',
      month: '2026-11',
    ),
    Entry(
      id: '2',
      date: '2026-12-10',
      amount: 250,
      type: 'out',
      categoryId: 'groceries',
      accountId: 'a1',
      month: '2026-11',
    ),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the label names the period, not the calendar month', () {
    expect(
      periodLabel('2026-11', 25, ar: false),
      '25 Nov - 24 Dec',
      reason: 'his month starts on the 25th',
    );
    // A period that runs into the next year names both years, the way the
    // Analysis screen has always written it: he asked for one period, written
    // one way, on every screen.
    expect(
      periodLabel('2026-12', 25, ar: false),
      '25 Dec 2026 - 24 Jan 2027',
    );
    // Day 1 is the calendar month, and stays its name.
    expect(periodLabel('2026-11', 1, ar: false), 'November 2026');
  });

  testWidgets('the arrows move the period the numbers are counted over', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    await store.load();
    store.data = _data();

    await tester.pumpWidget(
      MaterialApp(
        home: MoneyScope(
          palette: Palette.light,
          strings: MoneyStrings('en'),
          rtl: false,
          store: store,
          child: AnimatedBuilder(
            animation: store,
            builder: (BuildContext c, Widget? _) =>
                Scaffold(body: AnalysisScreen(store: store)),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    // Twice on purpose, and both times the same words: the bar above the
    // screen and the label inside the total's own card, so a screenshot of the
    // figure always says which stretch of time it is.
    expect(find.text('25 Nov - 24 Dec'), findsNWidgets(2));
    expect(find.text('November 2026'), findsNothing);

    final MonthBar bar = tester.widget<MonthBar>(find.byType(MonthBar));
    expect(bar.onPrev, isNotNull, reason: 'the arrows are wired');
    expect(bar.onNext, isNotNull);

    bar.onNext!();
    await tester.pump(const Duration(milliseconds: 300));
    expect(store.data.month, '2026-12');
    // A stretch that crosses a year names both years, so "25 Dec - 24 Jan"
    // can never be read as the wrong winter.
    expect(find.text('25 Dec 2026 - 24 Jan 2027'), findsNWidgets(2));

    bar.onPrev!();
    await tester.pump(const Duration(milliseconds: 300));
    expect(store.data.month, '2026-11');
  });
}
