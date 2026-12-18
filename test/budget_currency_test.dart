/// A budget is one currency, and the screen says which one and what it leaves
/// out.
///
/// Two holes from the currency audit, both in the missing-concept group:
///
/// - The budget screen labelled every figure with a fixed "EGP", whatever
///   currency the money was actually in. With the display currency set to USD
///   the pounds became dollars by label alone, which is exactly the conversion
///   this app does not do.
/// - The budget counts the currency the money is in, so spending in another
///   currency under a budgeted category was missing from the spend with no word
///   about it. It is named now.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/format.dart';
import 'package:moneyday/data/models.dart';

/// One EGP account and one USD wallet, both holding money, a food category
/// with a limit on it, and one expense in each currency.
MoneyData _ledger({String display = 'EGP'}) => MoneyData(
  settings: Settings(currency: display, monthStart: 1),
  month: '2026-12',
  accounts: <Account>[
    Account(id: 'egp', name: 'CIB', opening: 10000, currency: 'EGP'),
    Account(id: 'usd', name: 'USD Wallet', opening: 2000, currency: 'USD'),
  ],
  categories: <Category>[
    Category(id: 'food', en: 'Food', ar: 'الأكل'),
    Category(id: 'groceries', en: 'Groceries', ar: 'بقالة', group: 'food'),
  ],
  // A limit on the leaf: a limit left on the parent heading is not added
  // to the plan (the parent is a heading, not a row).
  budgets: <String, double>{'groceries': 3000},
  goals: <Goal>[],
  bills: <Bill>[],
  entries: <Entry>[
    Entry(
      id: 'e-1',
      date: '2026-12-05',
      amount: 400,
      type: 'out',
      accountId: 'egp',
      categoryId: 'groceries',
      month: '2026-12',
    ),
    // The same kind of spending, in dollars, under the same limit.
    Entry(
      id: 'e-2',
      date: '2026-12-06',
      amount: 60,
      type: 'out',
      accountId: 'usd',
      categoryId: 'groceries',
      month: '2026-12',
    ),
  ],
);

void main() {
  test('the budget counts the currency the money is in, not the setting', () {
    // He set the display to USD and does hold dollars, so dollars are the
    // primary currency and the budget counts the dollar spending. The pounds
    // are the ones left out - and named.
    final MoneyData d = _ledger(display: 'USD');
    expect(d.moneyCurrency, 'USD');
    expect(d.budgetSpent, 60);
    expect(d.budgetTotal, 3000);
    expect(d.budgetSpendInOtherCurrencies.single.key, 'EGP');
    expect(d.budgetSpendInOtherCurrencies.single.value, 400);
  });

  test('a dollar setting over pound money still counts the pounds', () {
    // The case the fixed "EGP" label got wrong the other way round: the
    // setting says USD but every account is in pounds, so the budget is in
    // pounds and says so.
    final MoneyData d = MoneyData(
      settings: Settings(currency: 'USD', monthStart: 1),
      month: '2026-12',
      accounts: <Account>[
        Account(id: 'egp', name: 'CIB', opening: 10000, currency: 'EGP'),
      ],
      categories: <Category>[
        Category(id: 'groceries', en: 'Groceries', ar: 'بقالة'),
      ],
      budgets: <String, double>{'groceries': 3000},
      goals: <Goal>[],
      bills: <Bill>[],
      entries: <Entry>[
        Entry(
          id: 'e-1',
          date: '2026-12-05',
          amount: 400,
          type: 'out',
          accountId: 'egp',
          categoryId: 'groceries',
          month: '2026-12',
        ),
      ],
    );
    expect(d.moneyCurrency, 'EGP');
    expect(d.budgetSpent, 400);
    expect(d.budgetSpendInOtherCurrencies, isEmpty);
  });

  test('spending in another currency is named, not dropped', () {
    final MoneyData d = _ledger();
    final List<MapEntry<String, double>> other =
        d.budgetSpendInOtherCurrencies;
    expect(other.length, 1);
    expect(other.first.key, 'USD');
    expect(other.first.value, 60);
    // And it stays out of the budget itself: the two are never added.
    expect(d.budgetSpent, 400);
  });

  test('nothing is named when everything is in one currency', () {
    final MoneyData d = MoneyData(
      settings: Settings(monthStart: 1),
      month: '2026-12',
      accounts: <Account>[
        Account(id: 'egp', name: 'CIB', opening: 10000, currency: 'EGP'),
      ],
      categories: <Category>[
        Category(id: 'groceries', en: 'Groceries', ar: 'بقالة'),
      ],
      budgets: <String, double>{'groceries': 3000},
      goals: <Goal>[],
      bills: <Bill>[],
      entries: <Entry>[
        Entry(
          id: 'e-1',
          date: '2026-12-05',
          amount: 400,
          type: 'out',
          accountId: 'egp',
          categoryId: 'groceries',
          month: '2026-12',
        ),
      ],
    );
    expect(d.budgetSpendInOtherCurrencies, isEmpty);
  });

  test('spending in another currency outside a budget is not named', () {
    // A currency he spent in, in a category with no limit, has nothing to do
    // with the budget screen and must not be announced there.
    final MoneyData d = MoneyData(
      settings: Settings(monthStart: 1),
      month: '2026-12',
      accounts: <Account>[
        Account(id: 'egp', name: 'CIB', opening: 10000, currency: 'EGP'),
        Account(id: 'usd', name: 'USD Wallet', opening: 2000, currency: 'USD'),
      ],
      categories: <Category>[
        Category(id: 'food', en: 'Food', ar: 'الأكل'),
        Category(id: 'fun', en: 'Fun', ar: 'ترفيه'),
      ],
      budgets: <String, double>{'food': 3000},
      goals: <Goal>[],
      bills: <Bill>[],
      entries: <Entry>[
        Entry(
          id: 'e-2',
          date: '2026-12-06',
          amount: 60,
          type: 'out',
          accountId: 'usd',
          categoryId: 'fun',
          month: '2026-12',
        ),
      ],
    );
    expect(d.budgetSpendInOtherCurrencies, isEmpty);
  });

  test('the currency a figure is labelled with follows the money', () {
    // The label the budget screen used to print was the fixed string "EGP";
    // this is the function that replaced it.
    expect(currencyLabel('EGP', false), 'EGP');
    expect(currencyLabel('USD', false), 'USD');
    expect(currencyLabel('USD', true), 'USD');
    expect(currencyLabel('EGP', true), 'ج.م');
  });
}
