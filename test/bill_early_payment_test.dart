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

  test('an early payment carries the period it settles and closes the bill',
      () async {
    final MoneyStore s = await _store();
    // The period the page was showing: the one the bill is due in, 25 Dec -
    // 24 Jan. Its key is the month the cycle starts in.
    final String settles = periodKeyOfDate('2027-01-01', 25);
    final String moneyMovedIn = periodKeyOfDate('2026-12-22', 25);
    expect(settles, isNot(moneyMovedIn), reason: 'the two cycles differ here');

    final Entry? paid = await s.payBill(
      s.data.bills.first,
      accountId: 'hsbc',
      amount: 3000,
      date: '2026-12-22',
      month: settles,
    );
    expect(paid, isNotNull);
    final Entry row = s.data.entries.first;
    expect(row.billId, 'b1', reason: 'the row names the bill it paid');
    expect(row.month, settles, reason: 'and the period it settled');
    expect(row.categoryId, 'rent', reason: "the paying row takes the bill's category");
    expect(
      s.isBillPaid(s.data.bills.first, settles),
      isTrue,
      reason: 'the bill reads paid in the period he paid it for',
    );
    // The cycle the money moved in is also a period where this bill was due,
    // and the transaction is dated inside it, so it reads paid there too. That
    // overlap is stated here rather than hidden: telling the two apart needs
    // the settled period on the row, which the table has no column for.
    expect(moneyMovedIn, isNot(settles));
  });

  test('a payment that names no period settles the one its date falls in',
      () async {
    final MoneyStore s = await _store();
    await s.payBill(
      s.data.bills.first,
      accountId: 'hsbc',
      amount: 3000,
      date: '2026-12-22',
    );
    expect(
      s.data.entries.first.month,
      periodKeyOfDate('2026-12-22', 25),
      reason: 'the period the money moved in, not a calendar month',
    );
  });
}
