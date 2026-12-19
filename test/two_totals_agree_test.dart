/// The number on Home and the number on Accounts are the same number.
///
/// He had Home at 79,679.50 and Accounts at 78,179.50 on the same seed at the
/// same moment, 1,500 apart, and the only 1,500 in the ledger was a card
/// repayment. Home was the wrong one: it skipped any transfer that touched a
/// card at either end, so the money leaving CIB for the card was never
/// subtracted, while Accounts subtracted it. A man who cannot trust the number
/// on the front screen cannot trust anything behind it, so this is asserted
/// rather than assumed.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';

MoneyData _ledger({String cardName = 'CIB Credit Card'}) => MoneyData(
  settings: Settings(monthStart: 1),
  month: '2026-12',
  accounts: <Account>[
    // His numbers: CIB shows 65,134.50 after the 1,500 repayment, so it
    // opened at 66,634.50.
    Account(id: 'cib', name: 'CIB', opening: 66634.50, currency: 'EGP'),
    Account(id: 'cash', name: 'Cash', opening: -4105.00, currency: 'EGP'),
    Account(
      id: 'vod',
      name: 'Vodafone Cash',
      opening: 17150.00,
      currency: 'EGP',
    ),
    Account(
      id: 'card',
      name: cardName,
      kind: 'card',
      limit: 50000,
      opening: 0,
      currency: 'EGP',
    ),
  ],
  categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
  budgets: <String, double>{},
  goals: <Goal>[],
  bills: <Bill>[],
  entries: <Entry>[
    Entry(
      id: 't-1',
      date: '2026-12-13',
      amount: 1500,
      type: 'xfer',
      accountId: 'cib',
      toAccountId: 'card',
      month: '2026-12',
      time: '09:00',
    ),
  ],
);

/// What Accounts adds up: every account that carries a balance, its own figure.
double _accountsTotal(MoneyData d) {
  double total = 0;
  for (final Account a in d.balanceAccounts) {
    total += d.balanceOfAccount(a) ?? 0;
  }
  return total;
}

void main() {
  test('a card repayment leaves the account it was paid from', () {
    final MoneyData d = _ledger();
    expect(
      d.totalBalance,
      78179.50,
      reason:
          'the figure Accounts printed: CIB 65,134.50 after the repayment, '
          'Cash -4,105, Vodafone Cash 17,150',
    );
    expect(_accountsTotal(d), d.totalBalance);
  });

  test('Home and Accounts agree, whatever the accounts are called', () {
    for (final String name in <String>['CIB Credit Card', 'Visa', 'بطاقة']) {
      final MoneyData d = _ledger(cardName: name);
      expect(
        d.totalBalance,
        closeTo(_accountsTotal(d), 0.0001),
        reason: 'the hero and the accounts list must print one number',
      );
    }
  });

  test('a transfer between two balance accounts still moves nothing', () {
    final MoneyData base = _ledger();
    final MoneyData moved = MoneyData(
      settings: base.settings,
      month: base.month,
      accounts: base.accounts,
      categories: base.categories,
      budgets: base.budgets,
      goals: base.goals,
      bills: base.bills,
      entries: <Entry>[
        ...base.entries,
        Entry(
          id: 't-2',
          date: '2026-12-14',
          amount: 500,
          type: 'xfer',
          accountId: 'cib',
          toAccountId: 'cash',
          month: '2026-12',
        ),
      ],
    );
    expect(
      moved.totalBalance,
      base.totalBalance,
      reason: 'money moving between two of his own accounts is not new money',
    );
    expect(moved.totalBalance, closeTo(_accountsTotal(moved), 0.0001));
  });

  test(
    'a cash advance from the card lands in the account that received it',
    () {
      final MoneyData base = _ledger();
      final MoneyData advance = MoneyData(
        settings: base.settings,
        month: base.month,
        accounts: base.accounts,
        categories: base.categories,
        budgets: base.budgets,
        goals: base.goals,
        bills: base.bills,
        entries: <Entry>[
          ...base.entries,
          Entry(
            id: 't-3',
            date: '2026-12-15',
            amount: 1000,
            type: 'xfer',
            accountId: 'card',
            toAccountId: 'cib',
            month: '2026-12',
          ),
        ],
      );
      expect(
        advance.totalBalance,
        base.totalBalance + 1000,
        reason: 'the cash really arrived, so the balance really rises',
      );
      expect(advance.totalBalance, closeTo(_accountsTotal(advance), 0.0001));
    },
  );

  test(
    'a card purchase is a debt, not a balance, and moves neither screen',
    () {
      final MoneyData base = _ledger();
      final MoneyData spent = MoneyData(
        settings: base.settings,
        month: base.month,
        accounts: base.accounts,
        categories: base.categories,
        budgets: base.budgets,
        goals: base.goals,
        bills: base.bills,
        entries: <Entry>[
          ...base.entries,
          Entry(
            id: 'e-1',
            date: '2026-12-16',
            amount: 390,
            type: 'out',
            categoryId: 'food',
            accountId: 'card',
            month: '2026-12',
          ),
        ],
      );
      expect(spent.totalBalance, base.totalBalance);
      expect(spent.totalBalance, closeTo(_accountsTotal(spent), 0.0001));
    },
  );
}
