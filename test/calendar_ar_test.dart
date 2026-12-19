/// The Arabic calendar grid, asserted rather than eyeballed.
///
/// A mirrored grid whose dates sit under the wrong weekday looks perfectly
/// fine in a screenshot, which is why it is checked here instead. Egypt's week
/// starts on Saturday, so the Arabic header is a different order from the
/// English one, and every date has to move with it.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/i18n/latin_digits.dart';

Future<MaterialLocalizations> _loc(String code) =>
    GlobalMaterialLocalizations.delegate.load(Locale(code));

/// The same list the app's own pickers draw from, so this covers the delegate
/// chain the build actually uses rather than the raw package data.
Future<MaterialLocalizations> _app(String code) =>
    LatinDigitsLocalizationsDelegate().load(Locale(code));

/// The column a date sits in, counted from the locale's own first day of the
/// week. DateTime.weekday is Monday 1 to Sunday 7; firstDayOfWeekIndex is
/// Sunday 0 to Saturday 6.
int column(DateTime d, int firstDayIndex) =>
    (d.weekday % 7 - firstDayIndex + 7) % 7;

void main() {
  test('15 December 2026 is a Tuesday', () {
    expect(DateTime(2026, 12, 15).weekday, DateTime.tuesday);
  });

  test('the English grid puts Tuesday under T', () async {
    final MaterialLocalizations en = await _loc('en');
    expect(en.firstDayOfWeekIndex, 0, reason: 'Sunday first');
    final int col = column(DateTime(2026, 12, 15), en.firstDayOfWeekIndex);
    expect(col, 2, reason: 'third column of a Sunday-first week');
    expect(en.narrowWeekdays[col], 'T');
  });

  test('the Arabic grid starts on Saturday and the 15th lands on Tuesday', () async {
    final MaterialLocalizations ar = await _loc('ar');
    expect(ar.firstDayOfWeekIndex, 6, reason: 'Saturday first');

    final int col = column(DateTime(2026, 12, 15), ar.firstDayOfWeekIndex);
    expect(col, 3, reason: 'fourth column of a Saturday-first week');

    // narrowWeekdays is always Sunday-first whatever the locale, so a date's
    // own letter is read by its weekday, and the header is that same list
    // rotated to the locale's first day. The cell above the 15th has to be the
    // 15th's own letter: that is the whole point of a grid.
    expect(ar.narrowWeekdays[DateTime.tuesday % 7], 'ث');
    final List<String> header = List<String>.generate(
      7,
      (int i) => ar.narrowWeekdays[(ar.firstDayOfWeekIndex + i) % 7],
    );
    expect(header[0], 'س', reason: 'the first column is Saturday');
    expect(header[col], 'ث', reason: 'the 15th sits under Tuesday');
    expect(ar.narrowWeekdays.length, 7);
  });

  test(
    'every date in the month advances exactly one column, wrapping',
    () async {
      final MaterialLocalizations ar = await _loc('ar');
      final int first = ar.firstDayOfWeekIndex;
      // December 2026 starts on a Tuesday and has 31 days.
      expect(DateTime(2026, 12, 1).weekday, DateTime.tuesday);
      for (int i = 1; i < 31; i++) {
        final DateTime a = DateTime(2026, 12, i);
        final DateTime b = DateTime(2026, 12, i + 1);
        expect(
          column(b, first),
          (column(a, first) + 1) % 7,
          reason: 'day $i to ${i + 1}',
        );
        // And the weekday itself moves with it, so the header cannot drift.
        expect(b.weekday % 7, (a.weekday % 7 + 1) % 7);
      }
      expect(DateTime(2026, 12, 31).weekday, DateTime.thursday);
      expect(column(DateTime(2026, 12, 31), first), 5);
    },
  );

  test('every Arabic weekday initial is distinct and Sunday is ح', () async {
    final MaterialLocalizations ar = await _app('ar');
    final List<String> d = ar.narrowWeekdays;
    expect(d.length, 7);
    expect(
      d.toSet().length,
      7,
      reason: 'no two days may print the same letter',
    );
    expect(d[DateTime.sunday % 7], 'ح');
    expect(d[DateTime.friday % 7], 'ج');
    // The header the picker draws, in the order it draws it.
    final List<String> header = List<String>.generate(
      7,
      (int i) => d[(ar.firstDayOfWeekIndex + i) % 7],
    );
    expect(header, <String>['س', 'ح', 'ن', 'ث', 'ر', 'خ', 'ج']);
  });
}
