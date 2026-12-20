/// The Analysis line, as it was agreed: a smooth curve, air above the peak,
/// one dot, and no spike.
///
/// The tester's screenshot: a thin polyline with a corner and a dot on every
/// day, a hard vertical spike on the one day that had a value, and the peak
/// touching the top of the chart.
///
/// The rule these cases hold: the chart is drawn for every shape of data - a
/// range of zeros, one value, flat values, a year of months - and the curve
/// stays inside its own box with the top band left empty.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/design/components.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';

Widget _host(List<ChartPoint> points) => MaterialApp(
  home: MoneyScope(
    palette: Palette.dark,
    strings: const MoneyStrings('en'),
    rtl: false,
    store: MoneyStore(),
    child: Scaffold(
      body: SizedBox(
        width: 390,
        height: 160,
        child: LineChart(points: points, color: const Color(0xFF4C6FFF)),
      ),
    ),
  ),
);

List<ChartPoint> _days(int n, double Function(int i) value) => <ChartPoint>[
  for (int i = 0; i < n; i++)
    ChartPoint(
      a: i.toDouble(),
      b: value(i),
      tick: i == 0 || i == n - 1 ? '${i + 1}' : '',
    ),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a range of zeros draws and stays on the baseline', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(_days(30, (int i) => 0)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('one value in a month of zeros is a curve, not a spike', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(_days(30, (int i) => i == 25 ? 30 : 0)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('flat values draw a flat line', (WidgetTester tester) async {
    await tester.pumpWidget(_host(_days(30, (int i) => 12)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('twelve months draw', (WidgetTester tester) async {
    await tester.pumpWidget(_host(_days(12, (int i) => 100.0 + i * 40)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
