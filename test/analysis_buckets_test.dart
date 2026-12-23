/// The chart draws spending on the day it happened.
///
/// He asked for this to be proven rather than shown: money spent on eight
/// different days must arrive at the painter as eight separate points, at the
/// right place along the axis, with the right value, and zeros everywhere else.
/// A collapse onto one day - the shape a bug would take - has to fail here
/// instead of waiting for him to notice it on his phone.
///
/// The same for the longer periods: a week bucket is the sum of the days inside
/// it, and a month bucket is the sum of the weeks inside it.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/period.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/design/trend_chart.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/analysis_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One period: 25 Nov - 24 Dec 2026, which is 30 days, starting on the 25th.
const String _period = '2026-11';

/// Day 1 of the period is 25 Nov, day 30 is 24 Dec.
String _day(int d) => dateAtPeriodDay(_period, 25, d);

Entry _row(String id, int day, double amount, {String type = 'out'}) => Entry(
  id: id,
  date: _day(day),
  amount: amount,
  type: type,
  categoryId: 'food',
  accountId: 'a1',
);

MoneyData _data(List<Entry> rows) => MoneyData(
  settings: Settings(monthStart: 25),
  month: _period,
  accounts: <Account>[Account(id: 'a1', name: 'CIB', currency: 'EGP')],
  categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
  budgets: <String, double>{},
  goals: <Goal>[],
  bills: <Bill>[],
  entries: rows,
);

Future<void> _pump(WidgetTester tester, MoneyData data) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore store = MoneyStore();
  await store.load();
  store.data = data;
  await tester.pumpWidget(
    MaterialApp(
      home: MoneyScope(
        palette: Palette.dark,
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
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

TrendChart _chart(WidgetTester tester) =>
    tester.widget<TrendChart>(find.byType(TrendChart));

Future<void> _range(WidgetTester tester, String label) async {
  await tester.tap(find.text(label).last);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('one month: one point per day, on the day it happened', (
    WidgetTester tester,
  ) async {
    // Four days, four magnitudes, none of them a round number: a value put on
    // the wrong day cannot pass by coincidence.
    final MoneyData d = _data(<Entry>[
      _row('a', 1, 10.25),
      _row('b', 5, 250.50),
      _row('c', 12, 3.75),
      _row('d', 30, 1000),
    ]);
    await _pump(tester, d);
    final TrendChart chart = _chart(tester);

    expect(chart.values.length, 30, reason: 'a day per point, quiet days too');
    expect(chart.labels.length, chart.values.length);

    final List<int> nonZero = <int>[
      for (int i = 0; i < chart.values.length; i++)
        if (chart.values[i] != 0) i,
    ];
    expect(nonZero, <int>[0, 4, 11, 29], reason: 'days 1, 5, 12 and 30');
    expect(chart.values[0], 10.25);
    expect(chart.values[4], 250.50);
    expect(chart.values[11], 3.75);
    expect(chart.values[29], 1000);
    for (final int i in <int>[1, 2, 3, 5, 10, 13, 20, 28]) {
      expect(chart.values[i], 0, reason: 'nothing happened on day ${i + 1}');
    }
    // The line and the figure on the card are the same money.
    expect(
      chart.values.fold<double>(0, (double a, double b) => a + b),
      closeTo(1264.50, 0.001),
    );
    // The axis starts and ends where the period does.
    expect(chart.labels.first, '25 Nov');
    expect(chart.labels.last, '24 Dec');
    // The bubble sits on the biggest day, which is day 30.
    expect(chart.tooltipValue.replaceAll(',', ''), contains('1,000'.replaceAll(',', '')));
  });

  testWidgets('three months: a week bucket is the sum of its days', (
    WidgetTester tester,
  ) async {
    final MoneyData d = _data(<Entry>[
      _row('a', 1, 100), // first week of the window
      _row('b', 2, 50), // same week: the bucket holds both
      _row('c', 8, 20), // second week
    ]);
    await _pump(tester, d);
    await _range(tester, '3 months');
    final TrendChart chart = _chart(tester);

    // 25 Sep - 24 Dec is 91 days, so 13 weeks of seven days, counted from the
    // window's own first day: 25 Nov is day 62 of the window, which is week 9.
    expect(chart.values.length, 13);
    expect(chart.values[8], 150, reason: 'two entries in the same week');
    expect(chart.values[9], 20, reason: 'the next week');
    for (int i = 0; i < chart.values.length; i++) {
      if (i == 8 || i == 9) continue;
      expect(chart.values[i], 0, reason: 'week ${i + 1} holds nothing');
    }
    expect(chart.values.fold<double>(0, (double a, double b) => a + b), 170);
  });

  testWidgets('six and twelve months: a month bucket is the sum of its days', (
    WidgetTester tester,
  ) async {
    final MoneyData d = _data(<Entry>[
      _row('a', 1, 100), // the current period, 25 Nov - 24 Dec
      _row('b', 3, 25), // same period
      _row('c', -5, 40), // the period before it
    ]);
    await _pump(tester, d);

    await _range(tester, '6 months');
    TrendChart chart = _chart(tester);
    expect(chart.values.length, 6);
    expect(chart.values.last, 125, reason: 'the current period sums its days');
    expect(chart.values[4], 40, reason: 'the period before it');
    for (int i = 0; i < 4; i++) {
      expect(chart.values[i], 0);
    }

    await _range(tester, '12 months');
    chart = _chart(tester);
    expect(chart.values.length, 12);
    expect(chart.values.last, 125);
    expect(chart.values[10], 40);
    for (int i = 0; i < 10; i++) {
      expect(chart.values[i], 0);
    }
    expect(
      chart.values.fold<double>(0, (double a, double b) => a + b),
      165,
      reason: 'every bucket counted once',
    );
  });

  testWidgets('income is its own series, on its own days', (
    WidgetTester tester,
  ) async {
    final MoneyData d = _data(<Entry>[
      _row('a', 1, 100),
      _row('i1', 2, 900, type: 'in'),
      _row('i2', 20, 100, type: 'in'),
    ]);
    await _pump(tester, d);
    await tester.tap(find.text('Income').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    final TrendChart chart = _chart(tester);
    expect(chart.values[1], 900);
    expect(chart.values[19], 100);
    expect(chart.values[0], 0, reason: 'spending is not on the income line');
    expect(chart.values.fold<double>(0, (double a, double b) => a + b), 1000);
  });
}
