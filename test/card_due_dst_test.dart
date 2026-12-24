/// A card's due date across the night the clocks move.
///
/// His rule: a charge is due the card's window after its own date, the purchase
/// day counting as day 1, so 1 November with a 55-day card is due 25 December.
/// The window used to be added as elapsed hours, and on the night Egypt's clocks
/// go back, 54 times 24 hours from 1 October lands on 23 November at 23:00: every
/// charge whose window crossed that night named its due date a day early, in
/// Activity and on the card's own screen. Days are calendar days here.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';

String _ymd(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

void main() {
  test('the rule he stated: 1 November on a 55-day card is due 25 December', () {
    expect(_ymd(MoneyData.dueFrom('2026-11-01', 55)), '2026-12-25');
  });

  test('a window that crosses the autumn clock change keeps its day', () {
    expect(_ymd(MoneyData.dueFrom('2026-10-01', 55)), '2026-11-24');
    expect(_ymd(MoneyData.dueFrom('2027-09-20', 55)), '2027-11-13');
  });

  test('a window that crosses the spring change keeps its day', () {
    expect(_ymd(MoneyData.dueFrom('2026-03-01', 55)), '2026-04-24');
    expect(_ymd(MoneyData.dueFrom('2026-04-01', 55)), '2026-05-25');
  });

  test('every date in a year lands on the calendar day it should', () {
    for (int m = 1; m <= 12; m++) {
      for (final int day in <int>[1, 15, 28]) {
        final String date =
            '2026-${m.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
        final DateTime start = DateTime(2026, m, day);
        final DateTime want = DateTime(start.year, start.month, start.day + 54);
        expect(_ymd(MoneyData.dueFrom(date, 55)), _ymd(want), reason: date);
      }
    }
  });

  test('whole days between two days ignore the clocks', () {
    // 25 October to 24 November is 30 days on the calendar; the clocks went
    // back on the way, so the elapsed hours are 30 days and one hour.
    expect(
      MoneyData.calendarDaysBetween(
        DateTime(2026, 10, 25),
        DateTime(2026, 11, 24),
      ),
      30,
    );
    expect(
      MoneyData.calendarDaysBetween(
        DateTime(2026, 3, 25),
        DateTime(2026, 4, 24),
      ),
      30,
    );
    expect(
      MoneyData.calendarDaysBetween(
        DateTime(2026, 12, 1),
        DateTime(2026, 12, 1),
      ),
      0,
    );
  });
}
