/// A number never crosses a currency boundary unconverted.
///
/// He added a USD account, transferred 200 from CIB (EGP) to it, and the USD
/// account went from 0 to 200 USD: 200 pounds became 200 dollars, about fifty
/// times the value, with no warning and no rate. Home then showed 12,500 EGP
/// while the accounts summed to 12,300 plus 200 dollars that appeared in no
/// total at all - money shown that is not there, and money hidden that is.
///
/// The app has no exchange rate, so the honest answer is that a transfer stays
/// in one currency. The destination list offers only accounts in the source's
/// currency, and a cross-currency row that predates this is not added to any
/// balance.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/format.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

MoneyData _data({List<Entry>? entries}) => MoneyData(
  settings: Settings(monthStart: 1, currency: 'EGP'),
  month: '2026-12',
  accounts: <Account>[
    Account(id: 'cib', name: 'CIB', opening: 11800, currency: 'EGP'),
    Account(id: 'usd', name: 'Dollar account', opening: 0, currency: 'USD'),
    Account(id: 'cash', name: 'Cash', opening: 500, currency: 'EGP'),
  ],
  categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
  budgets: <String, double>{},
  goals: <Goal>[],
  bills: <Bill>[],
  entries: entries ?? <Entry>[],
);

Entry _crossCurrencyTransfer() => Entry(
  id: 't-1',
  date: '2026-12-18',
  amount: 200,
  type: 'xfer',
  accountId: 'cib',
  toAccountId: 'usd',
  month: '2026-12',
  time: '18:36',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  _automationRule();
  _oneTotalPerCurrency();
  _signAgrees();
  _currencyIsAFact();
  _spendIsNeverHidden();
  _billsStayInTheirCurrency();
  _latentWrongNumbers();

  test('200 pounds does not arrive as 200 dollars', () {
    final MoneyData d = _data(entries: <Entry>[_crossCurrencyTransfer()]);
    final Account usd = d.accounts.firstWhere((Account a) => a.id == 'usd');
    expect(
      d.balanceOfAccount(usd),
      isNull,
      reason: 'the dollar account never received a figure in pounds',
    );
  });

  test('a cross-currency row takes the pounds out and puts no dollars in', () {
    final MoneyData withRow = _data(entries: <Entry>[_crossCurrencyTransfer()]);
    final MoneyData without = _data();
    expect(
      withRow.totalBalance,
      without.totalBalance - 200,
      reason: 'the pounds really left CIB, so the EGP total really drops',
    );
    expect(
      withRow.balanceByCurrency['USD'] ?? 0,
      0,
      reason: 'no dollar figure is invented out of a pound one',
    );
  });

  test('a transfer between two pound accounts still moves both', () {
    final MoneyData d = _data(
      entries: <Entry>[
        Entry(
          id: 't-2',
          date: '2026-12-18',
          amount: 200,
          type: 'xfer',
          accountId: 'cib',
          toAccountId: 'cash',
          month: '2026-12',
        ),
      ],
    );
    expect(
      d.balanceOfAccount(d.accounts.firstWhere((Account a) => a.id == 'cib')),
      11600,
    );
    expect(
      d.balanceOfAccount(d.accounts.firstWhere((Account a) => a.id == 'cash')),
      700,
    );
    expect(
      d.totalBalance,
      12300,
      reason: 'money that moved inside one currency',
    );
  });

  test('the destination list offers only accounts in the same currency', () {
    final MoneyData d = _data();
    final List<Account> targets = d.transferTargets('cib');
    expect(targets.map((Account a) => a.name).toList(), <String>[
      'Cash',
    ], reason: 'the dollar account is not a destination from a pound account');
    expect(
      d.transferTargets('usd'),
      isEmpty,
      reason: 'and there is nothing in dollars',
    );
    expect(
      d.transferTargets('cib').any((Account a) => a.currency == 'USD'),
      isFalse,
    );
  });
}

/// The same invariant, arriving by another door: a bank message is written in
/// one currency, so the account it is filed into has to be in that currency.
void _automationRule() {
  test('a pound message is filed into a pound account, never a dollar one', () {
    final MoneyData d = _data();
    expect(
      d.accountsInCurrency('EGP').map((Account a) => a.name).toList(),
      <String>['CIB', 'Cash'],
    );
    expect(
      d.accountsInCurrency('USD').map((Account a) => a.name).toList(),
      <String>['Dollar account'],
    );
    expect(
      d.accountsInCurrency('').length,
      3,
      reason: 'a message with no currency does not restrict the list',
    );
  });
}

/// One currency, one total. The donut and the hero print the same figure, and
/// the foreign balance is named on its own line rather than summed in.
void _oneTotalPerCurrency() {
  test('the ring and the hero cannot print two totals for one currency', () {
    final MoneyData d = _data(
      entries: <Entry>[
        Entry(
          id: 'e-usd',
          date: '2026-12-18',
          amount: 100,
          type: 'out',
          categoryId: 'food',
          accountId: 'usd',
          month: '2026-12',
        ),
      ],
    );
    // The dollar account is not part of the pound total, and the pound total is
    // the one figure both surfaces read.
    final List<Account> ring = d.balanceAccounts
        .where((Account a) => d.currencyOfAccount(a.id) == d.moneyCurrency)
        .toList();
    final double ringTotal = ring.fold<double>(
      0,
      (double a, Account x) => a + (d.balanceOfAccount(x) ?? 0),
    );
    expect(ringTotal, d.totalBalance);
    expect(
      ringTotal,
      12300,
      reason: 'CIB 11,800 plus Cash 500, and no dollars',
    );
    expect(
      d.otherMoneyCurrencies
          .map((MapEntry<String, double> e) => e.key)
          .toList(),
      <String>['USD'],
      reason: 'the dollar balance is named on its own line, with its own code',
    );
  });
}

/// The negative dollar line had the same root as the two totals: one function
/// counted a cross-currency arrival and the other did not, so the accounts list
/// said +100 and the hero's line said -100 for the same account. They agree now.
void _signAgrees() {
  test('a foreign account that received a cross-currency transfer reads the same '
      'on both surfaces', () {
    final MoneyData d = MoneyData(
      settings: Settings(monthStart: 1, currency: 'EGP'),
      month: '2026-12',
      accounts: <Account>[
        Account(id: 'cib', name: 'CIB', opening: 12500, currency: 'EGP'),
        Account(id: 'usd', name: 'Dollar account', opening: 0, currency: 'USD'),
      ],
      categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
      budgets: <String, double>{},
      goals: <Goal>[],
      bills: <Bill>[],
      entries: <Entry>[
        // 100 crossed from a pound account into the dollar one, and 100 dollars
        // were spent from it.
        Entry(
          id: 't-1',
          date: '2026-12-18',
          amount: 100,
          type: 'xfer',
          accountId: 'cib',
          toAccountId: 'usd',
          month: '2026-12',
        ),
        Entry(
          id: 'e-1',
          date: '2026-12-18',
          amount: 100,
          type: 'out',
          categoryId: 'food',
          accountId: 'usd',
          month: '2026-12',
        ),
      ],
    );
    final double? perAccount = d.balanceOfAccount(
      d.accounts.firstWhere((Account a) => a.id == 'usd'),
    );
    final double perCurrency = d.balanceByCurrency['USD'] ?? 0;
    expect(
      perAccount,
      perCurrency,
      reason: 'the accounts list and the hero line read one number, not two',
    );
    expect(
      perCurrency,
      -100,
      reason:
          'the arrival is not counted, so only the spend shows: an '
          'explainable state, not a number that disagrees with itself',
    );
  });
}

/// An entry carries a number and no currency of its own: the account's currency
/// is what makes it pounds or dollars. So an account that already holds entries
/// cannot have its currency changed - that would relabel every one of them, a
/// 500 pound expense becoming a 500 dollar expense, with nothing said.
void _currencyIsAFact() {
  test('an account with entries is not free to change currency', () {
    final MoneyData empty = _data();
    expect(
      empty.accountHasEntries('cib'),
      isFalse,
      reason: 'a new account can still be set up right',
    );
    final MoneyData used = _data(
      entries: <Entry>[
        Entry(
          id: 'e-1',
          date: '2026-12-18',
          amount: 500,
          type: 'out',
          categoryId: 'food',
          accountId: 'cib',
          month: '2026-12',
        ),
      ],
    );
    expect(used.accountHasEntries('cib'), isTrue);
    // Either leg counts: money arriving is a number in this account's currency
    // just as much as money leaving.
    final MoneyData receiving = _data(
      entries: <Entry>[_crossCurrencyTransfer()],
    );
    expect(receiving.accountHasEntries('usd'), isTrue);
    expect(receiving.accountHasEntries('cash'), isFalse);
  });
}

/// Spending in another currency is never silently left out, and a currency
/// inside a sentence is a word, not a code.
void _spendIsNeverHidden() {
  test('a dollar expense is counted as spending, in its own currency', () {
    final MoneyData d = _data(
      entries: <Entry>[
        Entry(
          id: 'e-usd',
          date: '2026-12-18',
          amount: 100,
          type: 'out',
          categoryId: 'food',
          accountId: 'usd',
          month: '2026-12',
        ),
      ],
    );
    expect(d.spent, 0, reason: 'nothing was spent in pounds');
    expect(
      d.spentByCurrency['USD'],
      100,
      reason: 'the dollars were spent, and the figure exists',
    );
    expect(
      d.otherCurrencySpend.map((MapEntry<String, double> e) => e.key).toList(),
      <String>['USD'],
      reason: 'the screen has something to name rather than claim nothing',
    );
  });

  test(
    'a currency inside a sentence is a word in Arabic, a code as a label',
    () {
      expect(currencyWord('USD', true), 'دولار');
      expect(currencyWord('USD', false), 'USD');
      expect(
        currencyLabel('USD', true),
        'USD',
        reason: 'after a figure a code is right',
      );
      expect(currencyWord('EGP', true), 'جنيه');
    },
  );
}

/// The bill that took a dollar account to -400: a 500 pound bill paid from a
/// dollar account wrote -500 onto it. A bill's amount is a bare number, and the
/// account it is filed against is what makes it pounds or dollars.
void _billsStayInTheirCurrency() {
  test(
    'a bill is paid from an account in its own currency, or not at all',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final MoneyStore store = MoneyStore();
      await store.load();
      store.data = MoneyData(
        settings: Settings(monthStart: 1, currency: 'EGP'),
        month: '2026-12',
        accounts: <Account>[
          Account(id: 'cib', name: 'CIB', opening: 11800, currency: 'EGP'),
          Account(id: 'usd', name: 'USD Wallet', opening: 100, currency: 'USD'),
        ],
        categories: <Category>[
          Category(id: 'bills', en: 'Bills', ar: 'فواتير'),
        ],
        budgets: <String, double>{},
        goals: <Goal>[],
        bills: <Bill>[],
        entries: <Entry>[],
      );
      final Bill power = Bill(
        id: 'b1',
        name: 'Electricity',
        amount: 500,
        day: 5,
        accountId: 'cib',
        categoryId: 'bills',
      );
      store.data.bills = <Bill>[power];

      // The list offers the pound account only.
      expect(
        store.data.accountsForBill(power).map((Account a) => a.id).toList(),
        <String>['cib'],
      );
      expect(store.data.currencyOfBill(power), 'EGP');

      // And paying it from the dollar account is refused: nothing written, no
      // balance moved.
      final double before = store.data.balanceOfAccount(
        store.data.accounts.firstWhere((Account a) => a.id == 'usd'),
      )!;
      final Entry? refused = await store.payBill(
        power,
        accountId: 'usd',
        amount: 500,
        date: '2026-12-05',
      );
      expect(
        refused,
        isNull,
        reason: 'a pound bill is not paid from a dollar account',
      );
      expect(store.data.entries, isEmpty);
      expect(
        store.data.balanceOfAccount(
          store.data.accounts.firstWhere((Account a) => a.id == 'usd'),
        ),
        before,
      );

      // The pound account pays it as it always did.
      final Entry? paid = await store.payBill(
        power,
        accountId: 'cib',
        amount: 500,
        date: '2026-12-05',
      );
      expect(paid, isNotNull);
      expect(store.data.entries.length, 1);
    },
  );
}

/// The last two wrong numbers from the audit, both latent until now: Home's
/// comparison with last month walked every entry, and a card's remaining
/// balance counted a repayment from another currency as a payment of its debt.
void _latentWrongNumbers() {
  test('a card is not repaid by a figure in another currency', () {
    final MoneyData d = MoneyData(
      settings: Settings(monthStart: 1, currency: 'EGP'),
      month: '2026-12',
      accounts: <Account>[
        Account(
          id: 'card',
          name: 'Visa',
          kind: 'card',
          limit: 50000,
          currency: 'EGP',
        ),
        Account(id: 'usd', name: 'USD Wallet', opening: 1000, currency: 'USD'),
      ],
      categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
      budgets: <String, double>{},
      goals: <Goal>[],
      bills: <Bill>[],
      entries: <Entry>[
        Entry(
          id: 'c-1',
          date: '2026-12-10',
          amount: 1000,
          type: 'out',
          categoryId: 'food',
          accountId: 'card',
          month: '2026-12',
        ),
        Entry(
          id: 't-1',
          date: '2026-12-12',
          amount: 1000,
          type: 'xfer',
          accountId: 'usd',
          toAccountId: 'card',
          month: '2026-12',
        ),
      ],
    );
    final Account card = d.accounts.firstWhere((Account a) => a.id == 'card');
    final Entry charge = d.entries.firstWhere((Entry e) => e.id == 'c-1');
    expect(
      d.cardRemainingFor(card, charge),
      1000,
      reason: 'a dollar figure does not pay off a pound debt',
    );
  });

  test('last month is compared in one currency', () {
    // Same amounts, one in pounds and one in dollars: only the pound one can be
    // compared with this month's pound spend.
    final MoneyData d = MoneyData(
      settings: Settings(monthStart: 1, currency: 'EGP'),
      month: '2026-12',
      accounts: <Account>[
        Account(id: 'cib', name: 'CIB', opening: 0, currency: 'EGP'),
        Account(id: 'usd', name: 'USD Wallet', opening: 0, currency: 'USD'),
      ],
      categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
      budgets: <String, double>{},
      goals: <Goal>[],
      bills: <Bill>[],
      entries: <Entry>[
        Entry(
          id: 'p-1',
          date: '2026-11-10',
          amount: 500,
          type: 'out',
          categoryId: 'food',
          accountId: 'cib',
          month: '2026-11',
        ),
        Entry(
          id: 'p-2',
          date: '2026-11-10',
          amount: 500,
          type: 'out',
          categoryId: 'food',
          accountId: 'usd',
          month: '2026-11',
        ),
      ],
    );
    double pounds = 0;
    for (final Entry e in d.entries) {
      if (e.type != 'out' || e.month != '2026-11') continue;
      if (d.currencyOfAccount(e.accountId) != d.moneyCurrency) continue;
      pounds += e.amount;
    }
    expect(pounds, 500, reason: 'the dollar month is not a pound month');
  });
}
