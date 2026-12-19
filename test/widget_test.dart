import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/shell.dart';

void main() {
  testWidgets('shell builds with the demo store', (WidgetTester tester) async {
    final MoneyStore store = MoneyStore();
    await tester.pumpWidget(
      MaterialApp(
        home: Shell(
          store: store,
          palette: Palette.dark,
          strings: const MoneyStrings('en'),
        ),
      ),
    );
    await tester.pump();
    // A smoke test: the shell builds a frame without throwing. The old check
    // looked for the word "Moneyday" in the header, which the approved design
    // no longer prints, so it was asserting a screen that had moved on.
    expect(tester.takeException(), isNull);
    expect(find.byType(Scaffold), findsWidgets);
  });
}
