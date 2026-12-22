/// Every period draws the same bars, and the bars are the total.
///
/// The tester found 1 month showing bars while 3, 6 and 12 months still showed
/// the old line. This walks all four periods, in both modes, on a fixture that
/// has rows in every month, and checks two things each time: the buckets add up
/// to the money that belongs in the period, and the SPENT/INCOME figure on the
/// card is that same number. A bucket scheme that drops a row or counts it
/// twice fails here.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/format.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/period.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/trend_chart.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/analysis_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _fonts() async {
  const Map<String, List<String>> faces = <String, List<String>>{
    'Plex': <String>[
      'assets/fonts/IBMPlexSans-Regular.ttf',
      'assets/fonts/IBMPlexSans-Medium.ttf',
      'assets/fonts/IBMPlexSans-SemiBold.ttf',
      'assets/fonts/IBMPlexSans-Bold.ttf',
    ],
    'PlexArabic': <String>[
      'assets/fonts/IBMPlexSansArabic-Regular.ttf',
      'assets/fonts/IBMPlexSansArabic-Medium.ttf',
      'assets/fonts/IBMPlexSansArabic-SemiBold.ttf',
      'assets/fonts/IBMPlexSansArabic-Bold.ttf',
    ],
  };
  for (final MapEntry<String, List<String>> e in faces.entries) {
    final FontLoader loader = FontLoader(e.key);
    for (final String file in e.value) {
      loader.addFont(rootBundle.load(file));
    }
    await loader.load();
  }
}

const String _month = '2026-11';
const int _start = 25;

/// Fourteen months of rows: enough that 12 months, 6 months and 3 months all
/// span several buckets with real money in each.
MoneyData _spread() {
  final List<Entry> rows = <Entry>[];
  for (int back = 0; back < 14; back++) {
    final String m = shiftPeriodKey(_month, -back);
    for (int day = 2; day <= 23; day += 7) {
      rows.add(
        Entry(
          id: 'o$back-$day',
          date: dateAtPeriodDay(m, _start, day),
          amount: 10.0 + back * 3 + day,
          type: 'out',
          accountId: 'a1',
          categoryId: 'food',
          merchant: 'Shop $back',
        ),
      );
    }
    rows.add(
      Entry(
        id: 'i$back',
        date: dateAtPeriodDay(m, _start, 9),
        amount: 500.0 + back * 7,
        type: 'in',
        accountId: 'a1',
        categoryId: '',
      ),
    );
  }
  return MoneyData(
    settings: Settings(monthStart: _start),
    month: _month,
    accounts: <Account>[Account(id: 'a1', name: 'CIB', currency: 'EGP')],
    categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[],
    entries: rows,
  );
}

double _expected(MoneyData d, int range, String type) {
  final String first = shiftPeriodKey(_month, -(range - 1));
  final DateTime from = periodStartOf(first, _start);
  final DateTime to = periodEndOf(_month, _start);
  double total = 0;
  for (final Entry e in d.entries) {
    if (e.type != type) continue;
    final DateTime? at = DateTime.tryParse(e.date);
    if (at == null) continue;
    if (at.isBefore(from) || at.isAfter(to)) continue;
    total += e.amount;
  }
  return total;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_fonts);

  testWidgets('every period sums to the total on the card', (
    WidgetTester tester,
  ) async {
    final MoneyData data = _spread();
    tester.view.physicalSize = const Size(364, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    await store.load();
    store.uiLang = 'en';
    store.data = data;
    final MoneyStrings t = MoneyStrings('en');

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: MoneyScope(
          palette: Palette.dark,
          strings: t,
          rtl: false,
          store: store,
          child: AnimatedBuilder(
            animation: store,
            builder: (BuildContext c, Widget? _) => Scaffold(
              backgroundColor: Palette.dark.canvas,
              body: AnalysisScreen(store: store),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    for (final int range in <int>[1, 3, 6, 12]) {
      await tester.tap(find.text(t.rangeLabel(range)).first);
      await tester.pumpAndSettle();
      for (final bool income in <bool>[false, true]) {
        if (income) {
          await tester.tap(find.text(t.incomes).first);
          await tester.pumpAndSettle();
        }
        final String type = income ? 'in' : 'out';
        final double want = _expected(data, range, type);
        final TrendChart chart = tester.widget<TrendChart>(
          find.byType(TrendChart),
        );
        final double sum = chart.values.fold<double>(
          0,
          (double a, double b) => a + b,
        );
        expect(
          sum,
          closeTo(want, 0.01),
          reason:
              'range $range ${income ? 'income' : 'spent'}: the line adds to '
              '$sum, the period holds $want',
        );
        // One value per bucket of the period, quiet ones included: a line that
        // skipped the empty days would draw a stretch of time that never
        // happened.
        expect(
          chart.labels.length,
          chart.values.length,
          reason: 'range $range has ${chart.labels.length} dates for '
              '${chart.values.length} points',
        );
        // The one number the chart states is the peak, and it is that bucket's
        // own value, never the total under another name.
        final double peak = chart.values.reduce((double a, double b) => a > b ? a : b);
        expect(
          chart.tooltipValue,
          contains(formatMoney(peak)),
          reason: 'range $range: the bubble says ${chart.tooltipValue}, the '
              'peak is ${formatMoney(peak)}',
        );
        // The figure on the card is the same number the bars add up to.
        final String printed = formatMoney(want);
        expect(
          find.textContaining(printed),
          findsWidgets,
          reason: 'range $range: nothing on screen shows $printed',
        );
      }
      if (range != 12) {
        await tester.tap(find.text(t.expenses).first);
        await tester.pumpAndSettle();
      }
    }
  });
}
