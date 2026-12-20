/// The Budget tab's icon: a circle with a quarter missing.
///
/// It was a piggy bank, which says "saving" rather than "a limit being spent".
/// The tester picked this shape from three, and it is the same in the bar and in
/// the quick action, so one idea has one mark.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the budget mark is the quarter-missing circle, in both places', () {
    final String shell = File('lib/shell.dart').readAsStringSync();
    final String home = File('lib/screens/home_screen_b.dart')
        .readAsStringSync();
    expect(shell, contains('Icons.data_usage_rounded'));
    expect(home, contains('Icons.data_usage_rounded'));
    expect(shell, isNot(contains('Icons.savings_rounded')));
    expect(home, isNot(contains('Icons.pie_chart_rounded')));
  });
}
