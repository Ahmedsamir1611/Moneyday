/// A movement the money covers must not be refused for the way doubles add up.
///
/// A balance is a running sum: 10.10 and 0.20 come to 10.299999999999999, not
/// 10.30. The refusal compared the two raw, so spending exactly 10.30 against
/// that balance was refused, in a sentence that printed the balance as 10.30:
/// the app telling him he has the money and refusing to let him spend it. Both
/// sides are compared in whole piasters now.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/balance_rule.dart';
import 'package:moneyday/data/models.dart';

MoneyData _withIncome(List<double> amounts) {
  final List<Entry> entries = <Entry>[
    for (int i = 0; i < amounts.length; i++)
      Entry(
        id: 'e$i',
        date: '2026-12-01',
        amount: amounts[i],
        type: 'in',
        accountId: 'a1',
      ),
  ];
  return MoneyData(
    settings: Settings(currency: 'EGP'),
    entries: entries,
    accounts: <Account>[
      Account(id: 'a1', name: 'Cash', kind: 'cash', currency: 'EGP'),
    ],
    categories: const <Category>[],
    budgets: <String, double>{},
    goals: const <Goal>[],
    bills: const <Bill>[],
    month: '2026-12',
  );
}

void main() {
  test('10.10 and 0.20 can be spent down to the last piaster', () {
    final MoneyData d = _withIncome(<double>[10.10, 0.20]);
    expect(
      refusalFor(
        d,
        accountId: 'a1',
        amount: 10.30,
        kind: 'out',
        date: '2026-12-20',
      ),
      isNull,
    );
  });

  test('0.70 and 0.10 can be spent down to the last piaster', () {
    final MoneyData d = _withIncome(<double>[0.70, 0.10]);
    expect(
      refusalFor(
        d,
        accountId: 'a1',
        amount: 0.80,
        kind: 'out',
        date: '2026-12-20',
      ),
      isNull,
    );
  });

  test('one piaster more than the balance is still refused', () {
    final MoneyData d = _withIncome(<double>[10.10, 0.20]);
    final BalanceRefusal? refused = refusalFor(
      d,
      accountId: 'a1',
      amount: 10.31,
      kind: 'out',
      date: '2026-12-20',
    );
    expect(refused, isNotNull);
    expect(refused!.card, isFalse);
  });

  test('a card refuses only past its limit, in piasters too', () {
    final MoneyData d = MoneyData(
      settings: Settings(currency: 'EGP'),
      entries: <Entry>[
        Entry(
          id: 'c1',
          date: '2026-12-02',
          amount: 100.10,
          type: 'out',
          accountId: 'card',
        ),
      ],
      accounts: <Account>[
        Account(
          id: 'card',
          name: 'CIB',
          kind: 'card',
          currency: 'EGP',
          limit: 100.30,
        ),
      ],
      categories: const <Category>[],
      budgets: <String, double>{},
      goals: const <Goal>[],
      bills: const <Bill>[],
      month: '2026-12',
    );
    expect(
      refusalFor(
        d,
        accountId: 'card',
        amount: 0.20,
        kind: 'out',
        date: '2026-12-20',
      ),
      isNull,
    );
    expect(
      refusalFor(
        d,
        accountId: 'card',
        amount: 0.21,
        kind: 'out',
        date: '2026-12-20',
      ),
      isNotNull,
    );
  });
}
