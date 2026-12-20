/// A money figure never counts. It arrives.
///
/// The tester watched 108.74 tick up to 130 and read the tick as the app
/// showing a wrong number before the right one. The figure is drawn true, fades
/// and rises into place, and a change crosses over from the old value to the
/// new - no in-between number at any frame.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/design/motion.dart';

Widget _host(double value) => MaterialApp(
  home: Scaffold(
    body: Center(
      child: AnimatedAmount(
        value: value,
        builder: (BuildContext c, double v) => Text('${v.toStringAsFixed(2)}'),
      ),
    ),
  ),
);

void main() {
  testWidgets('the first frame is the real figure, not a count from zero', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(130));
    await tester.pump();
    expect(find.text('130.00'), findsOneWidget);
    expect(find.text('0.00'), findsNothing);
  });

  testWidgets('a change crosses over, and no middle value is ever drawn', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(130));
    await tester.pumpAndSettle();
    await tester.pumpWidget(_host(108.74));

    // Halfway through the switch both figures are on their way, and the only
    // numbers on screen are the old one and the new one.
    await tester.pump(const Duration(milliseconds: 80));
    final List<String> shown = <String>[
      for (final Text t in tester.widgetList<Text>(find.byType(Text)))
        t.data ?? '',
    ];
    for (final String s in shown) {
      expect(
        <String>['130.00', '108.74'],
        contains(s),
        reason: 'a figure that is not true was drawn: $s',
      );
    }
    await tester.pumpAndSettle();
    expect(find.text('108.74'), findsOneWidget);
    expect(find.text('130.00'), findsNothing);
  });

  testWidgets('the motion is short: nothing waits on it', (
    WidgetTester tester,
  ) async {
    expect(kValueIn.inMilliseconds, lessThanOrEqualTo(200));
    expect(kValueOut.inMilliseconds, lessThan(kValueIn.inMilliseconds));
  });
}
