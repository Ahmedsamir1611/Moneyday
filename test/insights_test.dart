/// The Insights figures are computed from his own data and say nothing that is
/// already printed, and a missing one is left out rather than shown as zero.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';

MoneyData _data() => MoneyData(
  settings: Settings(monthStart: 25),
  month: '2026-12',
  accounts: <Account>[Account(id: 'a1', name: 'Cash', kind: 'cash')],
  categories: <Category>[
    Category(id: 'food', en: 'Food', ar: 'الأكل'),
    Category(id: 'groceries', en: 'Groceries', ar: 'بقالة', group: 'food'),
    Category(id: 'taxi', en: 'Taxi', ar: 'تاكسي', group: 'food'),
  ],
  budgets: <String, double>{'groceries': 3000, 'taxi': 900, 'ghost': 500},
  goals: <Goal>[],
  bills: <Bill>[],
  entries: <Entry>[
    Entry(
      id: '1',
      date: '2026-12-26',
      amount: 1200,
      type: 'out',
      categoryId: 'groceries',
      accountId: 'a1',
      merchant: 'Carrefour',
      month: '2026-12',
    ),
    Entry(
      id: '2',
      date: '2026-12-27',
      amount: 640,
      type: 'out',
      categoryId: 'taxi',
      accountId: 'a1',
      merchant: 'Uber',
      month: '2026-12',
    ),
    Entry(
      id: '3',
      date: '2026-12-28',
      amount: 90,
      type: 'out',
      categoryId: 'groceries',
      accountId: 'a1',
      merchant: 'Bakery',
      month: '2026-12',
    ),
    // A transfer of the cycle: not spending, so not in any of these figures.
    Entry(
      id: '4',
      date: '2026-12-29',
      amount: 5000,
      type: 'xfer',
      categoryId: '',
      accountId: 'a1',
      toAccountId: 'a2',
      month: '2026-12',
    ),
    // Outside the cycle (25 Nov - 24 Dec): not counted.
    Entry(
      id: '5',
      date: '2026-11-10',
      amount: 999,
      type: 'out',
      categoryId: 'groceries',
      accountId: 'a1',
      merchant: 'Old',
      month: '2026-11',
    ),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('budget left counts only categories he has and only this cycle', () {
    final MoneyData d = _data();
    expect(d.budgetTotal, 3900, reason: 'the ghost id has no category');
    expect(d.budgetSpent, 1930, reason: '1200 + 640 + 90, nothing outside');
  });

  test(
    'the biggest payments are spending, biggest first, transfers excluded',
    () {
      final MoneyData d = _data();
      final List<Entry> top = d.biggestExpenses();
      expect(top.map((Entry e) => e.merchant).toList(), <String>[
        'Carrefour',
        'Uber',
        'Bakery',
      ]);
    },
  );

  test('nothing is invented when there is nothing to say', () {
    final MoneyData empty = MoneyData(
      settings: Settings(),
      month: '2026-12',
      accounts: <Account>[],
      categories: <Category>[],
      budgets: <String, double>{},
      goals: <Goal>[],
      bills: <Bill>[],
      entries: <Entry>[],
    );
    expect(empty.budgetTotal, 0);
    expect(empty.biggestExpenses(), isEmpty);
  });

  test(
    'an account balance moves once per transfer side, and is honest when empty',
    () {
      final MoneyData d = MoneyData(
        settings: Settings(),
        month: '2026-12',
        accounts: <Account>[
          Account(id: 'a1', name: 'Cash', kind: 'cash', opening: 100),
          Account(id: 'a2', name: 'Bank', kind: 'bank', opening: 1000),
          Account(id: 'a3', name: 'Empty', kind: 'bank'),
          Account(id: 'c1', name: 'Card', kind: 'card', opening: 500),
        ],
        categories: <Category>[],
        budgets: <String, double>{},
        goals: <Goal>[],
        bills: <Bill>[],
        entries: <Entry>[
          Entry(
            id: '1',
            date: '2026-12-02',
            amount: 200,
            type: 'xfer',
            categoryId: '',
            accountId: 'a2',
            toAccountId: 'a1',
            month: '2026-12',
          ),
          Entry(
            id: '2',
            date: '2026-12-03',
            amount: 50,
            type: 'out',
            categoryId: '',
            accountId: 'a1',
            month: '2026-12',
          ),
        ],
      );
      expect(d.balanceOfAccount(d.accounts[0]), 250, reason: '100 + 200 - 50');
      expect(d.balanceOfAccount(d.accounts[1]), 800, reason: '1000 - 200');
      expect(
        d.balanceOfAccount(d.accounts[2]),
        isNull,
        reason: 'nothing yet, not zero',
      );
      expect(
        d.balanceOfAccount(d.accounts[3]),
        isNull,
        reason: 'a card is a debt',
      );
      expect(d.balanceAccounts.length, 3, reason: 'the card is not a balance');
    },
  );
}
