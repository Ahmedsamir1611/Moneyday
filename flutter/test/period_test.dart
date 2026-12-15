import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/period.dart';

void main() {
  test('a period is named by the month it starts in', () {
    expect(periodKeyOf(DateTime(2025, 12, 25), 25), '2025-12');
    expect(periodKeyOf(DateTime(2025, 12, 24), 25), '2025-11');
    expect(periodKeyOf(DateTime(2026, 1, 1), 25), '2025-12');
    expect(periodKeyOf(DateTime(2026, 1, 25), 25), '2026-01');
  });

  test('day 1 is the calendar month', () {
    for (final int d in <int>[1, 5, 15, 28, 31]) {
      expect(periodKeyOf(DateTime(2026, 3, d), 1), '2026-03');
    }
  });

  test('a period ends the day before the next one starts', () {
    expect(periodEndOf('2026-01', 25), DateTime(2026, 2, 24));
    expect(periodEndOf('2026-01', 1), DateTime(2026, 1, 31));
    expect(periodLength('2026-01', 25), 31);
    expect(periodLength('2026-02', 1), 28);
    expect(periodLength('2026-02', 25), 28);
  });

  test('a day counts from the first day of its period', () {
    expect(periodDayOf('2026-01-25', '2026-01', 25), 1);
    expect(periodDayOf('2026-02-24', '2026-01', 25), 31);
    expect(periodDayOf('2026-02-25', '2026-01', 25), 0);
    expect(dateAtPeriodDay('2026-01', 25, 31), '2026-02-24');
    expect(dateAtPeriodDay('2026-01', 1, 31), '2026-01-31');
  });

  test('stepping a period crosses the year', () {
    expect(shiftPeriodKey('2026-01', -1), '2025-12');
    expect(shiftPeriodKey('2025-12', 1), '2026-01');
  });

  test('the start day is held to a day every month has', () {
    expect(clampStartDay(0), 1);
    expect(clampStartDay(31), 28);
    expect(clampStartDay(15), 15);
  });

  test('the month screen follows the start day', () {
    final MoneyData d = MoneyData(
      settings: Settings(monthStart: 25),
      entries: <Entry>[
        Entry(
            id: 1,
            date: '2026-01-24',
            amount: 100,
            type: 'out',
            categoryId: 'c',
            accountId: 'a',
            merchant: 'before',
            month: '2026-01',
            time: '10:00'),
        Entry(
            id: 2,
            date: '2026-01-26',
            amount: 250,
            type: 'out',
            categoryId: 'c',
            accountId: 'a',
            merchant: 'inside',
            month: '2026-01',
            time: '10:00'),
      ],
      accounts: <Account>[Account(id: 'a', name: 'Cash')],
      categories: <Category>[Category(id: 'c', en: 'Food', ar: 'أكل')],
      budgets: <String, double>{},
      goals: <Goal>[],
      bills: <Bill>[],
      month: '2026-01',
    );
    expect(d.monthEntries.length, 1);
    expect(d.monthEntries.single.merchant, 'inside');
    expect(d.daysInPeriod, 31);
  });
}
