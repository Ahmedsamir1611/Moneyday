import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';

MoneyData _data({
  required double limit,
  required List<Entry> entries,
  double opening = 0,
}) => MoneyData(
  settings: Settings(),
  entries: entries,
  accounts: <Account>[
    Account(id: 'cash', name: 'Cash', opening: 10000),
    Account(
      id: 'card',
      name: 'Card',
      kind: 'card',
      opening: opening,
      limit: limit,
    ),
  ],
  categories: <Category>[],
  budgets: <String, double>{},
  goals: <Goal>[],
  bills: <Bill>[],
  month: '2026-12',
);

Entry _e(
  int id,
  String date,
  double amount,
  String type, {
  String account = 'card',
  String to = '',
}) => Entry(
  id: '$id',
  date: date,
  amount: amount,
  type: type,
  accountId: account,
  toAccountId: to,
  month: date.substring(0, 7),
);

void main() {
  test('a card owes what was spent on it, not a balance', () {
    final MoneyData d = _data(
      limit: 20000,
      entries: <Entry>[
        _e(1, '2026-12-04', 1250, 'out'),
        _e(2, '2026-12-08', 640, 'out'),
      ],
    );
    expect(d.cardOwed(d.accountOf('card')!), 1890);
    expect(d.cardAvailable(d.accountOf('card')!), 20000 - 1890);
    // Money spent on a card is not money in the balance accounts.
    expect(d.balanceByCurrency['EGP'], 10000);
  });

  test('a repayment lowers what is due and is not income', () {
    final MoneyData d = _data(
      limit: 20000,
      entries: <Entry>[
        _e(1, '2026-12-04', 1250, 'out'),
        _e(2, '2026-12-13', 500, 'xfer', account: 'cash', to: 'card'),
      ],
    );
    final Account card = d.accountOf('card')!;
    expect(d.cardOwed(card), 750);
    expect(d.monthEntries.where((Entry e) => e.isIncome).length, 0);
    expect(d.spent, 1250);
  });

  test('the purchase day counts as day one, so the window is 55 days inclusive', () {
    // His own example: bought 1 November, due 25 December.
    expect(MoneyData.dueFrom('2026-11-01', 55), DateTime(2026, 12, 25));
    // February, where an off-by-one shows: 1 January + 54 lands on 24 February.
    expect(MoneyData.dueFrom('2027-01-01', 55), DateTime(2027, 2, 24));
    expect(MoneyData.dueFrom('2027-02-01', 55), DateTime(2027, 3, 27));
  });

  test('each charge keeps its own due date, oldest first', () {
    final MoneyData d = _data(
      limit: 20000,
      entries: <Entry>[
        _e(1, '2026-12-04', 1250, 'out'),
        _e(2, '2026-12-08', 640, 'out'),
        _e(3, '2026-12-13', 500, 'xfer', account: 'cash', to: 'card'),
      ],
    );
    final Account card = d.accountOf('card')!;
    final List<CardCharge> charges = d.cardCharges(card);
    // The repayment pays the older charge first, so what is left of the 4th is
    // 750 and the 8th is untouched.
    expect(charges.length, 2);
    expect(charges.first.amount, 750);
    expect(charges.first.due, DateTime(2027, 1, 27)); // 4 Dec + 54 days
    expect(charges.last.amount, 640);
    expect(charges.last.due, DateTime(2027, 1, 31)); // 8 Dec + 54 days
    expect(d.cardNextDue(card), DateTime(2027, 1, 27));
    expect(d.cardDue(card), 1390);
  });

  test('a card can be given its own number of days', () {
    final MoneyData d = MoneyData(
      settings: Settings(),
      entries: <Entry>[_e(1, '2026-11-01', 300, 'out')],
      accounts: <Account>[
        Account(
          id: 'card',
          name: 'Card',
          kind: 'card',
          limit: 5000,
          graceDays: 40,
        ),
      ],
      categories: <Category>[],
      budgets: <String, double>{},
      goals: <Goal>[],
      bills: <Bill>[],
      month: '2026-11',
    );
    final Account card = d.accountOf('card')!;
    expect(d.graceDaysOf(card), 40);
    expect(
      d.cardCharges(card).single.due,
      DateTime(2026, 12, 10),
    ); // 1 Nov + 39
    // A card with no number of its own uses the usual 55.
    expect(d.graceDaysOf(Account(id: 'x', name: 'X', kind: 'card')), 55);
  });

  test('a card that started with a debt owes it before anything else', () {
    final MoneyData d = _data(
      limit: 5000,
      opening: 300,
      entries: <Entry>[_e(1, '2026-12-04', 200, 'out')],
    );
    final Account card = d.accountOf('card')!;
    expect(d.cardOwed(card), 500);
    expect(d.cardDue(card), 500);
    expect(d.cardDueNow(card), isTrue);
  });
}
