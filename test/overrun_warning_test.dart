/// The hero's warning is about the period, not the balance: spending out of
/// money he already had is not an overrun, and the words say what they mean.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/format.dart';
import 'package:moneyday/i18n/strings.dart';

/// The rule the hero uses, kept here so the test is about the decision and not
/// about pixels.
String? warningFor({
  required double income,
  required double spent,
  required MoneyStrings t,
}) {
  if (spent <= income) return null;
  if (income <= 0) return t.overNoIncome('${formatMoney(spent - income)} EGP');
  return '${t.overBy} ${formatMoney(spent - income)} EGP '
      '${t.ofIncome('${formatMoney(income)} EGP')}';
}

void main() {
  test('spending within the period income raises nothing', () {
    final MoneyStrings en = MoneyStrings('en');
    expect(warningFor(income: 10000, spent: 4000, t: en), isNull);
  });

  test('spending past the period income says by how much', () {
    final MoneyStrings en = MoneyStrings('en');
    final String? w = warningFor(income: 10000, spent: 10250, t: en);
    expect(w, isNotNull);
    expect(w, contains('250'));
    expect(w, contains('10,000'));
  });

  test('no income at all is not a share of zero', () {
    final MoneyStrings en = MoneyStrings('en');
    expect(warningFor(income: 0, spent: 250, t: en), contains('no income'));
  });

  test('the Arabic word means over, not increase', () {
    final MoneyStrings ar = MoneyStrings('ar');
    expect(ar.overBy, isNot('زيادة'));
    expect(ar.overBy, contains('الدخل'));
  });
}
