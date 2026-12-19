/// A display setting must never make money that exists read as zero.
///
/// The fault: an account held in EGP, the display currency set to USD, and Home
/// read BALANCE 0 with INCOME 0, SPENT 0 and no where-it-went block, because the
/// hero read the total of the display currency and the period's rows were
/// filtered to it. Setting the display back to EGP brought the 12,000 back.
///
/// There is no rate in this app, so the rule is: show the money in the currency
/// it is actually in, name that currency, and carry any other currency on its
/// own line. Never add unlike currencies, never hide an account, never zero.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/period.dart';

MoneyData _ledger({
  String displayCurrency = 'EGP',
  String accountCurrency = 'EGP',
}) {
  return MoneyData(
    settings: Settings(lang: 'en', currency: displayCurrency, monthStart: 25),
    accounts: <Account>[
      Account(
        id: 'cib',
        name: 'CIB',
        kind: 'bank',
        currency: accountCurrency,
        opening: 12000,
      ),
    ],
    categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[],
    entries: <Entry>[
      Entry(
        id: '1',
        date:
            '${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}-01',
        type: 'out',
        amount: 500,
        categoryId: 'food',
        accountId: 'cib',
      ),
    ],
    // The period key the store itself would use: the cycle that contains today
    // with a month start of the 25th.
    month: periodKeyOf(DateTime.now(), 25),
  );
}

void main() {
  test('an EGP account still counts while the display is set to USD', () {
    final MoneyData d = _ledger(displayCurrency: 'USD', accountCurrency: 'EGP');
    expect(
      d.totalBalance,
      11500,
      reason: 'the opening less the 500 spent: the money did not disappear',
    );
    expect(
      d.moneyCurrency,
      'EGP',
      reason: 'and the figure says which money it is',
    );
  });

  test(
    'the period keeps its income and spending in the money it is held in',
    () {
      final MoneyData d = _ledger(
        displayCurrency: 'USD',
        accountCurrency: 'EGP',
      );
      expect(d.monthEntries.length, 1);
      expect(d.spent, 500);
      expect(d.income, 0);
    },
  );

  test('the where-it-went block has a row under a foreign display currency', () {
    final MoneyData d = _ledger(displayCurrency: 'USD', accountCurrency: 'EGP');
    // The block draws from the period's rows; with the old filter this list was
    // empty, which is why the whole block disappeared from Home.
    expect(d.monthEntries, isNotEmpty);
    expect(d.spent, 500);
  });

  test('two currencies are named apart, never added', () {
    final MoneyData d = MoneyData(
      settings: Settings(lang: 'en', currency: 'EGP', monthStart: 25),
      accounts: <Account>[
        Account(
          id: 'cib',
          name: 'CIB',
          kind: 'bank',
          currency: 'EGP',
          opening: 12000,
        ),
        Account(
          id: 'wise',
          name: 'Wise',
          kind: 'bank',
          currency: 'USD',
          opening: 300,
        ),
      ],
      categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
      budgets: <String, double>{},
      goals: <Goal>[],
      bills: <Bill>[],
      entries: <Entry>[],
      month: '2026-12',
    );
    expect(d.totalBalance, 12000);
    expect(d.otherMoneyCurrencies.length, 1);
    expect(d.otherMoneyCurrencies.first.key, 'USD');
    expect(d.otherMoneyCurrencies.first.value, 300);
  });

  test('with money only in a foreign currency the hero follows the money', () {
    final MoneyData d = _ledger(displayCurrency: 'EGP', accountCurrency: 'USD');
    expect(d.moneyCurrency, 'USD');
    expect(d.totalBalance, 11500, reason: 'the opening less the 500 spent');
  });

  test(
    'the Accounts headline is the money that exists, named in its currency',
    () {
      final MoneyData d = _ledger(
        displayCurrency: 'USD',
        accountCurrency: 'EGP',
      );
      final MapEntry<String, double> head = d.accountsHeadline;
      expect(head.key, 'EGP', reason: 'not the display currency');
      expect(
        head.value,
        11500,
        reason: 'never a zero headline while money exists',
      );
    },
  );

  test('one EGP account under a USD display reads 11,850 EGP, never 0 USD', () {
    // His exact case: one CIB account holding 11,850 EGP, nothing in USD, the
    // display currency set to USD. The headline must name the money it has.
    final DateTime now = DateTime.now();
    final MoneyData d = MoneyData(
      settings: Settings(lang: 'en', currency: 'USD', monthStart: 25),
      accounts: <Account>[
        Account(
          id: 'cib',
          name: 'CIB',
          kind: 'bank',
          currency: 'EGP',
          opening: 11850,
        ),
      ],
      categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
      budgets: <String, double>{},
      goals: <Goal>[],
      bills: <Bill>[],
      entries: <Entry>[],
      month: periodKeyOf(now, 25),
    );
    final MapEntry<String, double> head = d.accountsHeadline;
    expect(head.key, 'EGP');
    expect(head.value, 11850);
    expect(
      d.balanceByCurrency['USD'],
      isNull,
      reason: 'nothing is held in dollars',
    );
    expect(d.otherMoneyCurrencies, isEmpty, reason: 'one currency, one line');
  });

  test('the month a screen shows decides what it may claim', () {
    // The strip and the balance card belong to the cycle he is in. The rule the
    // screens use: show them only when the month on screen is that cycle.
    final DateTime now = DateTime.now();
    final String current = periodKeyOf(now, 25);
    final MoneyData d = _ledger(displayCurrency: 'EGP', accountCurrency: 'EGP');
    expect(d.month, current);
    final MoneyData other = MoneyData(
      settings: d.settings,
      accounts: d.accounts,
      categories: d.categories,
      budgets: d.budgets,
      goals: d.goals,
      bills: d.bills,
      entries: d.entries,
      month: '2027-02',
    );
    expect(
      other.month == current,
      isFalse,
      reason: 'browsing February is not the current cycle',
    );
  });
}
