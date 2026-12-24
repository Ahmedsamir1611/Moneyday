/// The month boundary across the two nights the clocks move.
///
/// His month runs from the 25th to the 24th, so the period that starts 25 March
/// always contains the night Egypt's clocks go forward, and the one that starts
/// 25 October always contains the night they go back. Both used to be measured
/// in elapsed hours: `periodEndOf('2026-03', 25)` came back as 23 April 23:00,
/// the header said "25 Mar - 23 Apr", and the period was counted a day short.
/// Days are calendar days here, and a period holds however many of them the
/// calendar says it holds.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/period.dart';

int _calendarDays(DateTime a, DateTime b) => DateTime.utc(b.year, b.month, b.day)
    .difference(DateTime.utc(a.year, a.month, a.day))
    .inDays +
    1;

void main() {
  test('the March period ends on the 24th, not the 23rd', () {
    final DateTime end = periodEndOf('2026-03', 25);
    expect(<int>[end.year, end.month, end.day], <int>[2026, 4, 24]);
    expect(periodLength('2026-03', 25), 31);
    expect(dateAtPeriodDay('2026-03', 25, 31), '2026-04-24');
  });

  test('the October period is 31 days over the night the clocks go back', () {
    expect(periodLength('2026-10', 25), 31);
    expect(dateAtPeriodDay('2026-10', 25, 31), '2026-11-24');
  });

  test('every month of five years holds the days the calendar says', () {
    for (int y = 2024; y <= 2028; y++) {
      for (int m = 1; m <= 12; m++) {
        final String key = '$y-${m.toString().padLeft(2, '0')}';
        for (final int s in <int>[1, 2, 15, 25, 28]) {
          final DateTime start = periodStartOf(key, s);
          final DateTime end = periodEndOf(key, s);
          final int len = periodLength(key, s);
          expect(len, _calendarDays(start, end), reason: '$key start day $s');
          for (int d = 1; d <= len; d++) {
            final String iso = dateAtPeriodDay(key, s, d);
            expect(periodDayOf(iso, key, s), d, reason: '$key day $d');
            final List<int> p = iso.split('-').map(int.parse).toList();
            final DateTime want =
                DateTime(start.year, start.month, start.day + d - 1);
            expect(<int>[p[0], p[1], p[2]],
                <int>[want.year, want.month, want.day],
                reason: '$key day $d');
          }
        }
      }
    }
  });
}
