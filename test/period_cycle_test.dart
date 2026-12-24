/// Which cycle today belongs to.
///
/// The tester's screenshot: on 20 December, with a cycle that starts on the
/// 25th, Home opened on "25 Dec - 24 Jan" and read "Day 0 of 31" with nothing
/// spent. The period had been carried over from the stored document - the web
/// app's calendar month - instead of being derived from today.
///
/// The rule these cases hold: the cycle that holds today is the one whose
/// start day has already passed, the end is a month later less a day, and the
/// day count is the dates' own difference.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/period.dart';
import 'package:moneyday/data/store.dart';

MoneyData _data({required String month, int start = 25}) => MoneyData(
  settings: Settings(lang: 'en', currency: 'EGP', monthStart: start),
  accounts: <Account>[],
  categories: <Category>[],
  budgets: <String, double>{},
  goals: <Goal>[],
  bills: <Bill>[],
  entries: <Entry>[],
  month: month,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the cycle that holds today is the one that already started', () {
    // 20 December, cycle starts on the 25th: the cycle is 25 Nov - 24 Dec.
    expect(periodKeyOf(DateTime(2026, 12, 20), 25), '2026-11');
    expect(periodStartOf('2026-11', 25), DateTime(2026, 11, 25));
    expect(periodEndOf('2026-11', 25), DateTime(2026, 12, 24));
    expect(periodLength('2026-11', 25), 30);
    expect(periodDayOf('2026-12-20', '2026-11', 25), 26);
  });

  test('the day the cycle starts is day 1 of the new one', () {
    expect(periodKeyOf(DateTime(2026, 12, 25), 25), '2026-12');
    expect(periodDayOf('2026-12-25', '2026-12', 25), 1);
    expect(periodStartOf('2026-12', 25), DateTime(2026, 12, 25));
    expect(periodEndOf('2026-12', 25), DateTime(2027, 1, 24));
    expect(periodLength('2026-12', 25), 31);
  });

  test('the day before it is the last day of the old one', () {
    expect(periodKeyOf(DateTime(2026, 12, 24), 25), '2026-11');
    expect(periodDayOf('2026-12-24', '2026-11', 25), 30);
    expect(periodEndOf('2026-11', 25), DateTime(2026, 12, 24));
  });

  test('the first of the month is in the cycle that started last month', () {
    expect(periodKeyOf(DateTime(2026, 12, 1), 25), '2026-11');
    expect(periodKeyOf(DateTime(2026, 12, 26), 25), '2026-12');
  });

  test('February, short and long, both end on the 24th', () {
    expect(periodStartOf('2026-02', 25), DateTime(2026, 2, 25));
    expect(periodEndOf('2026-02', 25), DateTime(2026, 3, 24));
    expect(periodLength('2026-02', 25), 28);
    // A leap February is one day longer, and the cycle still ends on the 24th.
    expect(periodStartOf('2028-02', 25), DateTime(2028, 2, 25));
    expect(periodEndOf('2028-02', 25), DateTime(2028, 3, 24));
    expect(periodLength('2028-02', 25), 29);
  });

  test('a cycle that starts in December ends in January', () {
    expect(periodStartOf('2026-12', 25), DateTime(2026, 12, 25));
    expect(periodEndOf('2026-12', 25), DateTime(2027, 1, 24));
    expect(periodKeyOf(DateTime(2027, 1, 3), 25), '2026-12');
    expect(periodKeyOf(DateTime(2027, 1, 25), 25), '2027-01');
  });

  test('a start day of 1 keeps the calendar month', () {
    expect(periodKeyOf(DateTime(2026, 12, 20), 1), '2026-12');
    expect(periodStartOf('2026-12', 1), DateTime(2026, 12, 1));
    expect(periodEndOf('2026-12', 1), DateTime(2026, 12, 31));
    expect(periodLength('2026-12', 1), 31);
    expect(periodKeyOf(DateTime(2026, 12, 1), 1), '2026-12');
  });

  test('the day index counts whole days inside the cycle', () {
    final MoneyData d = _data(month: periodKeyOf(DateTime.now(), 25));
    expect(d.daysElapsed, greaterThanOrEqualTo(1));
    expect(d.daysElapsed, lessThanOrEqualTo(d.daysInPeriod));
    expect(d.daysLeft, d.daysInPeriod - d.daysElapsed);
    // A past cycle is finished, a future one has not started.
    expect(_data(month: '2020-01').daysElapsed, _data(month: '2020-01').daysInPeriod);
    expect(_data(month: '2099-01').daysElapsed, 0);
  });

  test('a launch opens on the cycle that holds today, not on the stored one', () {
    // What the screenshot showed: the document carried 2026-12, the calendar
    // month, and the screen opened on it.
    final MoneyStore s = MoneyStore();
    s.data = _data(month: '2026-12', start: 25);
    s.openOnCurrentPeriod();
    expect(
      s.data.month,
      periodKeyOf(DateTime.now(), 25),
      reason: 'the calendar month in the document is not today\'s cycle',
    );
    // The start day decides which cycle that is, not the calendar.
    s.data = _data(month: '2026-12', start: 1);
    s.openOnCurrentPeriod();
    expect(s.data.month, periodKeyOf(DateTime.now(), 1));
  });

  test('a resume on a new day moves the screen to the new cycle', () {
    // What he saw at 01:10 on 25 December with a cycle that starts on the 25th:
    // the app had been open since the day before, so the month was still the
    // one it launched on - 25 Nov - 24 Dec, "day 30 of 30, 0 days left".
    final MoneyStore s = MoneyStore();
    s.data = _data(month: '2020-01', start: 25);
    s.refreshPeriod();
    expect(s.data.month, periodKeyOf(DateTime.now(), 25));
    expect(s.periodPinned, isFalse);
    // Already there: nothing changes, and nothing is announced.
    final String same = s.data.month;
    s.refreshPeriod();
    expect(s.data.month, same);
  });

  test('a month he moved to by hand survives a resume', () {
    final MoneyStore s = MoneyStore();
    s.data = _data(month: periodKeyOf(DateTime.now(), 25), start: 25);
    final String today = s.data.month;
    s.shiftMonth(-1);
    expect(s.periodPinned, isTrue);
    final String moved = s.data.month;
    expect(moved, isNot(today));
    s.refreshPeriod();
    expect(s.data.month, moved, reason: 'a resume must not pull the screen back');
    // Opening the app again is different: that lands on today's cycle.
    s.openOnCurrentPeriod();
    expect(s.data.month, today);
    expect(s.periodPinned, isFalse);
  });

  test('the new cycle is current from its first second', () {
    // 00:00 on the 25th belongs to the cycle that starts that day, and the
    // second before it does not.
    expect(periodKeyOf(DateTime(2026, 12, 25, 0, 0, 0), 25), '2026-12');
    expect(periodKeyOf(DateTime(2026, 12, 24, 23, 59, 59), 25), '2026-11');
    expect(periodStartOf('2026-12', 25), DateTime(2026, 12, 25));
    expect(periodEndOf('2026-12', 25), DateTime(2027, 1, 24));
  });
}
