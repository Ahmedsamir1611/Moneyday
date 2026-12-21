/// The date picker, from the one place it is drawn.
///
/// The bill sheet asked for a month with a list of months while the entry page
/// asked for a date with a calendar: two shapes for one question. Both now open
/// this - a full calendar, themed the same way - so a date is picked the same
/// way wherever the app asks for one.
library;

import 'package:flutter/material.dart';

import 'theme.dart';
import 'tokens.dart';

Future<DateTime?> showMoneyDatePicker(
  BuildContext context, {
  required Palette p,
  required DateTime initial,
  DateTime? first,
  DateTime? last,
  String helpText = '',
}) {
  final DateTime now = DateTime.now();
  return showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: first ?? DateTime(2015),
    lastDate: last ?? DateTime(now.year + 2, 12, 31),
    // The ring on today comes from the clock, not from the row being edited.
    currentDate: now,
    helpText: helpText.isEmpty ? null : helpText,
    builder: (BuildContext c, Widget? child) => Theme(
      data: Theme.of(c).copyWith(
        colorScheme: ColorScheme.fromSeed(
          seedColor: kAccent,
          brightness: p.bright ? Brightness.light : Brightness.dark,
        ),
        datePickerTheme: DatePickerThemeData(
          backgroundColor: p.surface,
          headerBackgroundColor: p.surface2,
          headerForegroundColor: p.ink,
          headerHeadlineStyle: MoneyText.base(
            p,
            size: 32,
            w: FontWeight.w700,
            height: 1.1,
            tracking: -0.02,
          ),
          headerHelpStyle: MoneyText.base(
            p,
            size: 12,
            w: FontWeight.w600,
            color: p.ink3,
            height: 1.2,
            tracking: 0.02,
          ),
          weekdayStyle: MoneyText.base(
            p,
            size: 12.5,
            w: FontWeight.w600,
            color: p.ink3,
            height: 1.2,
            tracking: 0,
          ),
          dayStyle: MoneyText.base(
            p,
            size: 14.5,
            w: FontWeight.w500,
            height: 1.2,
            tracking: 0,
          ),
          yearStyle: MoneyText.base(
            p,
            size: 14.5,
            w: FontWeight.w600,
            height: 1.2,
            tracking: 0,
          ),
          todayBorder: BorderSide(color: p.ink3, width: 1),
          todayForegroundColor: WidgetStatePropertyAll<Color>(p.ink2),
          dayForegroundColor: WidgetStateProperty.resolveWith<Color?>(
            (Set<WidgetState> st) =>
                st.contains(WidgetState.selected) ? Colors.white : p.ink,
          ),
          dayBackgroundColor: WidgetStateProperty.resolveWith<Color?>(
            (Set<WidgetState> st) =>
                st.contains(WidgetState.selected) ? kAccent : null,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: p.accentText,
            textStyle: MoneyText.base(
              p,
              size: 14,
              w: FontWeight.w600,
              height: 1.2,
              tracking: 0,
            ),
          ),
        ),
      ),
      child: child ?? const SizedBox.shrink(),
    ),
  );
}
