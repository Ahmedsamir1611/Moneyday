/// The due day the form was given, and the hero line when there is no income.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/reminders.dart';
import 'package:moneyday/i18n/strings.dart';

void main() {
  test('a typed due day is the due day', () {
    expect(parseDueDay('25'), 25, reason: 'typed 25, stored 25');
    expect(parseDueDay('1'), 1);
    expect(parseDueDay('31'), 31);
    expect(
      parseDueDay(''),
      1,
      reason: 'empty means the first, as the hint says',
    );
    expect(parseDueDay(' 7 '), 7);
  });

  test('a day that is not a day of a month is refused, not clamped', () {
    expect(parseDueDay('0'), isNull);
    expect(parseDueDay('32'), isNull);
    expect(
      parseDueDay('125'),
      isNull,
      reason: 'a typed 25 after a 1 is not day 31',
    );
    expect(parseDueDay('abc'), isNull);
  });

  test('opening the app at the bill hour keeps today\'s notice', () {
    final List<Bill> bills = <Bill>[
      Bill(id: 'b1', name: 'Internet', amount: 450, day: 18),
    ];
    // Exactly 09:00 on the due day.
    final DateTime atNine = DateTime(2026, 12, 18, 9);
    final List<BillNotice> notices = Reminders.billNotices(
      bills,
      atNine,
      lang: 'en',
    );
    expect(notices.length, 1);
    expect(
      notices.first.title.toLowerCase(),
      contains('due today'),
      reason: 'a bill due today is not a bill that was due yesterday',
    );
    expect(notices.first.when.day, 18);
  });

  test('no income is not a share of zero income', () {
    final MoneyStrings en = MoneyStrings('en');
    final MoneyStrings ar = MoneyStrings('ar');
    expect(en.overNoIncome('250 EGP'), isNot(contains('of 0')));
    expect(en.overNoIncome('250 EGP'), contains('no income'));
    expect(ar.overNoIncome('250 جنيه'), isNot(contains('من دخل 0')));
    expect(ar.overNoIncome('250 جنيه'), contains('دخل'));
  });
}
