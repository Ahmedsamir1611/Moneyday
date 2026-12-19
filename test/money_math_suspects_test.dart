/// Where a wrong number could hide without anyone noticing: a total built by
/// adding doubles, a value that prints two ways, and a rounding that loses a
/// piastre.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/format.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kSession: 'account',
    MoneyStore.kToken: 'token-for-tests',
  });
  final MoneyStore s = MoneyStore();
  await s.load();
  s.data.accounts.clear();
  s.data.entries.clear();
  s.data.categories.clear();
  s.data.budgets.clear();
  s.data.categories.add(Category(id: 'food', en: 'Food', ar: 'أكل'));
  s.data.categories.add(
    Category(id: 'groceries', en: 'Groceries', ar: 'بقالة', group: 'food'),
  );
  s.data.accounts.add(
    // Enough to hold the spends below: the no-negative-balance rule is not what
    // this file is testing.
    Account(id: 'a1', name: 'Cash', kind: 'cash', opening: 100000),
  );
  return s;
}

Entry _e(int id, double amount, {String date = '2026-12-10'}) => Entry(
  id: '$id',
  date: date,
  amount: amount,
  type: 'out',
  categoryId: 'groceries',
  accountId: 'a1',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => MoneyStore.pushOverride = null);

  test('a total built from many small amounts prints the exact sum', () async {
    final MoneyStore s = await _store();
    MoneyStore.pushOverride = () async => null;
    for (int i = 1; i <= 100; i++) {
      await s.upsertEntry(_e(i, 0.07));
    }
    final double total = s.data.entries.fold<double>(
      0,
      (double a, Entry e) => a + e.amount,
    );
    expect(
      formatMoney(total),
      '7',
      reason: 'a hundred sevenths of a pound is seven pounds',
    );
  });

  test('the same amount prints the same way everywhere', () {
    expect(formatMoney(0.1 + 0.2 + 119.7), formatMoney(120));
  });

  test(
    'a half piastre rounds the way money rounds, not the way doubles do',
    () {
      expect(formatMoney(2.675), '2.68');
      expect(formatMoney(1.005), '1.01');
    },
  );

  test(
    'the account balance is opening plus every row, to the piastre',
    () async {
      final MoneyStore s = await _store();
      MoneyStore.pushOverride = () async => null;
      s.data.accounts.clear();
      s.data.accounts.add(
        Account(id: 'a1', name: 'Cash', kind: 'cash', opening: 100),
      );
      await s.upsertEntry(_e(1, 33.33));
      await s.upsertEntry(_e(2, 0.01));
      final double bal = s.data.balanceOfAccount(s.data.accounts.first) ?? 0;
      expect(formatMoney(bal), formatMoney(100 - 33.33 - 0.01));
    },
  );

  test('the budget total is the sum of its rows, to the piastre', () async {
    final MoneyStore s = await _store();
    MoneyStore.pushOverride = () async => null;
    await s.upsertEntry(_e(1, 10.10));
    await s.upsertEntry(_e(2, 20.20));
    s.data.budgets['groceries'] = 1000;
    expect(formatMoney(s.data.budgetSpent), formatMoney(30.30));
  });
}
