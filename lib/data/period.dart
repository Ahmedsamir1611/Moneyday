/// The stretch of days the app calls a month.
///
/// A period is named by the month it starts in, as `yyyy-MM`, and runs from
/// [startDay] in that month to the day before [startDay] in the next one. Day 1
/// is the calendar month. Any other day moves the boundary, so a period named
/// 2026-01 with start day 25 covers 25 January to 24 February.
///
/// The day is kept between 1 and 28 so every month, February included, has it.
library;

/// The largest start day that exists in every month.
const int kMaxMonthStart = 28;

int clampStartDay(int day) =>
    day < 1 ? 1 : (day > kMaxMonthStart ? kMaxMonthStart : day);

String _ym(int year, int month) => '$year-${month.toString().padLeft(2, '0')}';

/// The period a date falls in, as `yyyy-MM`.
String periodKeyOf(DateTime date, int startDay) {
  final int s = clampStartDay(startDay);
  if (date.day >= s) return _ym(date.year, date.month);
  final DateTime previous = DateTime(date.year, date.month - 1, 1);
  return _ym(previous.year, previous.month);
}

/// The period a `yyyy-MM-dd` string falls in. An unreadable date lands in the
/// empty period, which holds no entries, rather than in a made-up one.
String periodKeyOfDate(String date, int startDay) {
  final List<String> parts = date.split('-');
  if (parts.length < 3) return '';
  final int? y = int.tryParse(parts[0]);
  final int? m = int.tryParse(parts[1]);
  final int? d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) return '';
  return periodKeyOf(DateTime(y, m, d), startDay);
}

/// One period forward ([delta] 1) or back ([delta] -1).
String shiftPeriodKey(String month, int delta) {
  final List<String> parts = month.split('-');
  final int y =
      int.tryParse(parts.isNotEmpty ? parts[0] : '') ?? DateTime.now().year;
  final int m =
      int.tryParse(parts.length > 1 ? parts[1] : '') ?? DateTime.now().month;
  final DateTime moved = DateTime(y, m + delta, 1);
  return _ym(moved.year, moved.month);
}

/// The first day of the period named [month].
DateTime periodStartOf(String month, int startDay) {
  final List<String> parts = month.split('-');
  final int y =
      int.tryParse(parts.isNotEmpty ? parts[0] : '') ?? DateTime.now().year;
  final int m =
      int.tryParse(parts.length > 1 ? parts[1] : '') ?? DateTime.now().month;
  final int last = DateTime(y, m + 1, 0).day;
  final int s = clampStartDay(startDay);
  return DateTime(y, m, s > last ? last : s);
}

/// Calendar arithmetic, not wall-clock arithmetic.
///
/// Every day in this file is a calendar day, and two of them are a whole number
/// of days apart however the clocks moved in between. Subtracting a
/// [Duration] from a local [DateTime] does not do that: on the night Egypt's
/// clocks go forward, 25 April minus 24 hours lands on 23 April at 23:00, so a
/// period that should end on the 24th ended on the 23rd and was a day short.
/// Counting through UTC keeps the calendar and throws the hour away.
DateTime _calendarDay(int year, int month, int day) =>
    DateTime(year, month, day);

int _daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

/// The last day of the period named [month], inclusive.
///
/// Built as a calendar day (the start day of the next period, one day back, with
/// the month rolled by the calendar itself) rather than as 24 hours earlier.
///
/// The day it names is always right. On the one night a year whose midnight the
/// clocks skip, the instant it returns reads 01:00 on that same day, because
/// 00:00 does not exist there; every caller compares or prints the date, never
/// the hour.
DateTime periodEndOf(String month, int startDay) {
  final String next = shiftPeriodKey(month, 1);
  final List<String> parts = next.split('-');
  final int y =
      int.tryParse(parts.isNotEmpty ? parts[0] : '') ?? DateTime.now().year;
  final int m =
      int.tryParse(parts.length > 1 ? parts[1] : '') ?? DateTime.now().month;
  final int s = clampStartDay(startDay);
  // Day 0 of a month is the last day of the one before it.
  return _calendarDay(y, m, s - 1);
}

/// How many days the period named [month] holds.
int periodLength(String month, int startDay) =>
    _daysBetween(periodStartOf(month, startDay), periodEndOf(month, startDay)) +
    1;

/// Where [date] sits inside [month], counting the first day as 1, or 0 when the
/// date is not in that period at all.
int periodDayOf(String date, String month, int startDay) {
  if (periodKeyOfDate(date, startDay) != month) return 0;
  final List<String> parts = date.split('-');
  final DateTime day = DateTime(
    int.parse(parts[0]),
    int.parse(parts[1]),
    int.parse(parts[2]),
  );
  return _daysBetween(periodStartOf(month, startDay), day) + 1;
}

/// The date at position [day] (1-based) in the period named [month].
///
/// Counted on the calendar: the day number is added to the day of the month and
/// the calendar rolls it, so a step over a clock change stays one day.
String dateAtPeriodDay(String month, int startDay, int day) {
  final DateTime start = periodStartOf(month, startDay);
  final DateTime d = _calendarDay(start.year, start.month, start.day + day - 1);
  return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
