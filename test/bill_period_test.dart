/// A bill payment belongs to the cycle its DATE falls in. With a month that
/// starts on the 25th, the 1st of a month is the case that breaks: it is in the
/// cycle before the one that carries its calendar month.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/period.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  s.data.accounts.clear();
  s.data.entries.clear();
  s.data.bills.clear();
  s.data.accounts.add(Account(id: 'qnb', name: 'QNB', kind: 'bank'));
  s.data.settings = s.data.settings.copyWith(monthStart: 25);
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the first of the month is paid in the cycle it falls in', () async {
    expect(periodKeyOfDate('2026-12-01', 25), '2026-11');
    expect(periodKeyOfDate('2026-12-25', 25), '2026-12');

    final MoneyStore s = await _store();
    final Bill bill = Bill(
      id: 'b-qnb',
      name: 'QNB Loan',
      amount: 1280.03,
      day: 1,
      accountId: 'qnb',
    );
    s.data.bills.add(bill);
    s.data.entries.add(
      Entry(
        id: '9001',
        date: '2026-12-01',
        amount: 1280.03,
        type: 'out',
        categoryId: 'cmx40kt83',
        accountId: 'qnb',
        merchant: 'QNB Loan',
        month: '2026-12',
        time: '21:10',
        billId: 'b-qnb',
      ),
    );

    expect(
      s.isBillPaid(bill, '2026-11'),
      isTrue,
      reason: '1 Dec sits in 25 Nov - 24 Dec',
    );
    expect(
      s.isBillPaid(bill, '2026-12'),
      isFalse,
      reason: '25 Dec - 24 Jan is the next cycle and nothing paid it',
    );
  });
}
