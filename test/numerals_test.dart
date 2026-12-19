/// One numeral convention: Latin digits everywhere, including inside
/// Material's own Arabic dialogs.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/i18n/latin_digits.dart';

void main() {
  test('the wrapper turns Arabic-Indic digits into Latin ones', () {
    expect(toLatinDigits('ديسمبر ٢٠٢٦'), 'ديسمبر 2026');
    expect(toLatinDigits('١٥'), '15');
    expect(toLatinDigits('۱۲۳'), '123');
    expect(toLatinDigits('no digits here'), 'no digits here');
  });

  test('Arabic dates come out in Latin digits, words untouched', () async {
    final MaterialLocalizations ar =
        await const LatinDigitsLocalizationsDelegate().load(const Locale('ar'));
    final String full = ar.formatFullDate(DateTime(2026, 12, 15));
    final String month = ar.formatMonthYear(DateTime(2026, 12, 15));

    // The words are still Arabic...
    expect(full.contains('الثلاثاء'), isTrue);
    expect(month.contains('ديسمبر'), isTrue);
    // ...and every digit in them is Latin.
    expect(RegExp('[٠-٩۰-۹]').hasMatch(full), isFalse, reason: full);
    expect(RegExp('[٠-٩۰-۹]').hasMatch(month), isFalse, reason: month);
    expect(full.contains('15'), isTrue);
    expect(month.contains('2026'), isTrue);
  });

  test('English is unchanged by the wrapper', () async {
    final MaterialLocalizations en =
        await const LatinDigitsLocalizationsDelegate().load(const Locale('en'));
    expect(
      en.formatFullDate(DateTime(2026, 12, 15)),
      contains('December 15, 2026'),
    );
    expect(en.firstDayOfWeekIndex, 0);
    expect(en.okButtonLabel, 'OK');
  });
}
