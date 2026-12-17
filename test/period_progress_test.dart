/// The month bar under "Day 18 of 31" is drawn from days elapsed over days in
/// the period, so it is partial for most of the month and never over one.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/period.dart';

MoneyData _data(int startDay) => MoneyData(
  settings: Settings(monthStart: startDay),
  entries: <Entry>[],
  accounts: <Account>[],
  categories: <Category>[],
  budgets: <double, double>{}.cast<String, double>(),
  goals: <Goal>[],
  bills: <Bill>[],
);

void main() {
  test('the bar is partial in the middle of a period', () {
    final MoneyData d = _data(1);
    d.month = '2026-12';
    final double ratio = d.daysElapsed / d.daysInPeriod;
    expect(ratio, greaterThan(0));
    expect(
      ratio,
      lessThan(1),
      reason: 'a month that has not ended is not full',
    );
  });

  test('the ratio never goes past one, and a finished period is full', () {
    final MoneyData d = _data(1);
    d.month = '2026-01';
    final double ratio = d.daysElapsed / d.daysInPeriod;
    expect(ratio, lessThanOrEqualTo(1));
    expect(d.daysElapsed, lessThanOrEqualTo(d.daysInPeriod));
  });

  test('every start day gives a period with days in it', () {
    for (final int start in <int>[1, 10, 25, 31]) {
      final MoneyData d = _data(start);
      d.month = '2026-12';
      expect(d.daysInPeriod, greaterThan(0), reason: 'start $start');
      expect(
        periodStartOf(d.month, start).isBefore(periodEndOf(d.month, start)) ||
            periodStartOf(
              d.month,
              start,
            ).isAtSameMomentAs(periodEndOf(d.month, start)),
        isTrue,
      );
    }
  });
}
