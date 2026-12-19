/// Two edges that quietly produce a wrong picture: a bank message written twice,
/// and a budget limit on a parent while the spending sits on its children.
import 'package:flutter_test/flutter_test.dart';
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
  // Enough to cover the imported spends: this file is about budgets, and the
  // no-negative-balance rule is not what it is testing.
  s.data.accounts.add(
    Account(id: 'a1', name: 'Cash', kind: 'cash', opening: 100000),
  );
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => MoneyStore.pushOverride = null);

  test('a limit on a parent counts the spending on its children', () async {
    final MoneyStore s = await _store();
    MoneyStore.pushOverride = () async => null;
    await s.upsertEntry(
      Entry(
        id: '1',
        date: '2026-12-10',
        amount: 200,
        type: 'out',
        categoryId: 'groceries',
        accountId: 'a1',
      ),
    );
    s.data.month = '2026-12';
    // A limit on the parent only, which is how a budget screen with a parent
    // row works when he sets the parent's number and leaves the child empty.
    s.data.budgets.clear();
    s.data.budgets['food'] = 1000;
    expect(
      s.data.budgetSpent,
      200,
      reason: 'the money was spent under Food, even if on Groceries',
    );
  });

  test('a limit on both does not count the same row twice', () async {
    final MoneyStore s = await _store();
    MoneyStore.pushOverride = () async => null;
    await s.upsertEntry(
      Entry(
        id: '1',
        date: '2026-12-10',
        amount: 200,
        type: 'out',
        categoryId: 'groceries',
        accountId: 'a1',
      ),
    );
    s.data.month = '2026-12';
    s.data.budgets.clear();
    s.data.budgets['food'] = 1000;
    s.data.budgets['groceries'] = 500;
    expect(s.data.budgetSpent, 200, reason: 'one row, one count');
    expect(
      s.data.budgetTotal,
      500,
      reason: 'the child limit is the one that counts',
    );
  });
}
