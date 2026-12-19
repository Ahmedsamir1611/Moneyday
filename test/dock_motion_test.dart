/// The bar has to answer a tap with movement, not with a swap.
///
/// He said the app is fast but nothing moves. The dock was the clearest case:
/// the fill behind the chosen tab jumped from one slot to the next in a single
/// frame. It now travels, and the icon it lands on lifts as it arrives.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/components.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  return s;
}

Future<void> _pumpDock(WidgetTester tester, MoneyStore store, int index) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: MoneyScope(
        palette: Palette.dark,
        strings: MoneyStrings('en'),
        rtl: false,
        store: store,
        child: Scaffold(
          body: Stack(
            children: <Widget>[
              Dock(
                labels: const <String>['Home', 'Activity', 'Analysis'],
                icons: const <IconData>[
                  Icons.home_rounded,
                  Icons.receipt_long_rounded,
                  Icons.insights_rounded,
                ],
                index: index,
                onChanged: (int _) {},
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

double _fillStart(WidgetTester tester) {
  final PositionedDirectional p = tester.widget<PositionedDirectional>(
    find.byType(PositionedDirectional).first,
  );
  return p.start!;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the fill travels between tabs instead of jumping', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store();
    await _pumpDock(tester, store, 0);
    await tester.pump(const Duration(milliseconds: 400));
    final double atFirst = _fillStart(tester);

    await _pumpDock(tester, store, 2);
    await tester.pump(const Duration(milliseconds: 90));
    // The animation is running: the fill is between the two slots, not on the
    // far one and not on the near one.
    final double mid = _fillStart(tester);
    expect(mid, greaterThan(atFirst));
    expect(mid, lessThan(atFirst + 1000));

    await tester.pump(const Duration(milliseconds: 400));
    final double settled = _fillStart(tester);
    expect(settled, greaterThan(mid), reason: 'it kept going to its slot');
  });

  testWidgets('the chosen icon is drawn larger than the others', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store();
    await _pumpDock(tester, store, 1);
    await tester.pump(const Duration(milliseconds: 400));
    final List<Transform> scales = tester
        .widgetList<Transform>(find.byType(Transform))
        .toList();
    final List<double> x = <double>[
      for (final Transform t in scales) t.transform.getMaxScaleOnAxis(),
    ];
    expect(x.any((double v) => v > 1.05), isTrue, reason: 'one icon lifts');
    expect(x.any((double v) => v <= 1.01), isTrue, reason: 'the rest do not');
  });
}
