/// The line under the balance on Home.
///
/// It used to compare this cycle's spending with this cycle's income and print
/// "Over by 30.50 of 70 EGP income" under a balance of +113.37. Two numbers
/// about two different things on one card, and he read the contradiction. What
/// is there now is the balance he can see, spread over the days he has left.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/format.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/home_screen_b.dart';

void main() {
  final MoneyStrings en = MoneyStrings('en');
  final MoneyStrings ar = MoneyStrings('ar');

  test('his own numbers: 113.37 over 4 days is 28.34 a day', () {
    final ({String? line, bool over}) line = heroSpendLine(
      balance: 113.37,
      daysLeft: 4,
      currencyCode: 'EGP',
      ar: false,
      t: en,
    );
    expect(line.line, '≈ 28.34 EGP a day');
    expect(line.over, isFalse, reason: 'there is money: not a warning');
  });

  test('the last day says what today has, not an average', () {
    final ({String? line, bool over}) line = heroSpendLine(
      balance: 113.37,
      daysLeft: 1,
      currencyCode: 'EGP',
      ar: false,
      t: en,
    );
    expect(line.line, '≈ 113.37 EGP left for today');
    expect(line.over, isFalse);
  });

  test('a balance past zero is over, and says by how much', () {
    final ({String? line, bool over}) line = heroSpendLine(
      balance: -30.5,
      daysLeft: 4,
      currencyCode: 'EGP',
      ar: false,
      t: en,
    );
    expect(line.line, 'Over by 30.50 EGP');
    expect(line.over, isTrue, reason: 'this one is the red line');
  });

  test('a cycle with no days left shows no average at all', () {
    for (final int days in <int>[0, -1]) {
      final ({String? line, bool over}) line = heroSpendLine(
        balance: 113.37,
        daysLeft: days,
        currencyCode: 'EGP',
        ar: false,
        t: en,
      );
      expect(line.line, isNull, reason: 'nothing to spread over $days days');
    }
  });

  test('the Arabic line is the same one figure, in the app\'s own digits', () {
    setNumeralsForLanguage('ar');
    addTearDown(() => setNumeralsForLanguage('en'));
    final ({String? line, bool over}) line = heroSpendLine(
      balance: 113.37,
      daysLeft: 4,
      currencyCode: 'EGP',
      ar: true,
      t: ar,
    );
    // The same currency label the card's badge carries, and the same digits as
    // every other figure on the screen.
    expect(line.line, '≈ ٢٨.٣٤ ج.م في اليوم');
    expect(line.over, isFalse);
  });

  test('the figure follows the currency the card is in', () {
    final ({String? line, bool over}) usd = heroSpendLine(
      balance: 113.37,
      daysLeft: 4,
      currencyCode: 'USD',
      ar: false,
      t: en,
    );
    expect(usd.line, contains('USD'));
    expect(usd.line, isNot(contains('EGP')));
  });
}
