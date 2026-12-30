/// Paying a bill early closes the period he was looking at.
///
/// His rent is due on day 1 and his cycle starts on the 25th, so the Bills page
/// opens on 25 Dec - 24 Jan. He paid it on 22 December: the money moved in the
/// November cycle, the page kept saying "paid 0 of 1" and "Upcoming", and the
/// transaction sat in Activity the whole time. A bill counts as paid when its
/// transaction exists - and the transaction has to say which period it settled.

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/period.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  MoneyStore.pushOverride = () async => null;
  MoneyStore.refreshOverride = () async => null;
  s.data = MoneyData(
    settings: Settings(lang: 'en', currency: 'EGP', monthStart: 25),
    accounts: <Account>[
      Account(id: 'hsbc', name: 'HSBC', kind: 'bank', currency: 'EGP', opening: 50000),
    ],
    categories: <Category>[Category(id: 'rent', en: 'Rent', ar: 'الإيجار')],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[
      Bill(
        id: 'b1',
        name: 'Rent',
        amount: 3000,
        day: 1,
        categoryId: 'rent',
        accountId: 'hsbc',
      ),
    ],
    entries: <Entry>[],
    month: '2026-12',
  );
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() {
    MoneyStore.pushOverride = null;
    MoneyStore.refreshOverride = null;
  });

  test('an early payment closes the period the page was showing', () async {
    final MoneyStore s = await _store();
    // The period the page was showing: the one the bill is due in, 25 Dec -
    // 24 Jan. Its key is the month the cycle starts in.
    final String settles = periodKeyOfDate('2027-01-01', 25);
    final String moneyMovedIn = periodKeyOfDate('2026-12-22', 25);
    expect(settles, isNot(moneyMovedIn), reason: 'the two cycles differ here');

    // Pay marks the bill and writes no transaction: the bank's message is the
    // transaction, and a second row from this button recorded the rent twice.
    await s.markBillPaid(s.data.bills.first, settles);
    expect(s.data.entries, isEmpty, reason: 'no row from the Pay button');
    expect(
      s.isBillPaid(s.data.bills.first, settles),
      isTrue,
      reason: 'the bill reads paid in the period he paid it for',
    );
    expect(
      s.isBillPaid(s.data.bills.first, moneyMovedIn),
      isFalse,
      reason: 'and the cycle the money did not move in is not claimed',
    );
  });

  test('a payment dated in the past is recorded today, in the period that falls in',
      () async {
    final MoneyStore s = await _store();
    await s.payBill(
      s.data.bills.first,
      accountId: 'hsbc',
      amount: 3000,
      date: '2026-12-22',
    );
    // His rule, and it has its own test in bill_payment_date_test: a payment
    // dated in the past moves today's money, not a day that has gone by. So the
    // period it settles is the one today falls in - and it is still a period
    // key, never a calendar month.
    final DateTime now = DateTime.now();
    final String today =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    expect(s.data.entries.first.date, today);
    expect(
      s.data.entries.first.month,
      periodKeyOfDate(today, 25),
      reason: 'the period the money moved in, not a calendar month',
    );
  });
}
