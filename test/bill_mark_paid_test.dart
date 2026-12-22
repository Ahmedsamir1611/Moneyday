/// Pay marks the bill paid and writes no transaction.
///
/// The automation records the rent from the bank's own message, so a row from
/// the Pay button made the same rent two records of one payment. Pay now marks
/// the period paid and nothing else - and a bill he marks himself has to stay
/// paid without a transaction, because a cash payment never has one.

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
    month: periodKeyOfDate('2026-12-22', 25),
  );
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() {
    MoneyStore.pushOverride = null;
    MoneyStore.refreshOverride = null;
  });

  test('marking a bill paid writes no entry and the bill reads paid', () async {
    final MoneyStore s = await _store();
    final String month = s.data.month;
    await s.markBillPaid(s.data.bills.first, month);
    expect(s.data.entries, isEmpty, reason: 'no second row for the same rent');
    expect(s.isBillPaid(s.data.bills.first, month), isTrue);
  });

  test('his own mark survives the mirror that drops stale flags', () async {
    final MoneyStore s = await _store();
    final String month = s.data.month;
    await s.markBillPaid(s.data.bills.first, month);
    // Any save runs the mirror, which clears a paid mark with nothing behind it.
    await s.persist();
    expect(
      s.data.bills.first.paidMonths.contains('$month${MoneyStore.handMark}'),
      isTrue,
      reason: 'his word is not a stale flag',
    );
    expect(s.isBillPaid(s.data.bills.first, month), isTrue);
  });

  test('the bank message for the rent is what pays it', () async {
    final MoneyStore s = await _store();
    final String month = s.data.month;
    // The automation's row: same name, same amount, on the bill's account.
    s.data.entries.add(
      Entry(
        id: 'e-rent',
        date: '2026-12-22',
        amount: 3000,
        type: 'out',
        categoryId: 'rent',
        accountId: 'hsbc',
        merchant: 'Rent',
        month: month,
        time: '13:05',
      ),
    );
    await s.persist();
    // The link is stamped where the row is written (the reader's path, covered
    // by background_rules_test); a row that is already in the ledger still
    // pays its bill by name, amount and account.
    expect(s.isBillPaid(s.data.bills.first, month), isTrue);
    expect(s.data.entries.length, 1, reason: 'still one row, not two');
  });

  test('un-paying takes his mark away', () async {
    final MoneyStore s = await _store();
    final String month = s.data.month;
    await s.markBillPaid(s.data.bills.first, month);
    await s.unpayBill(s.data.bills.first, month);
    expect(s.isBillPaid(s.data.bills.first, month), isFalse);
  });
}
