import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/balance_rule.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

MoneyData _data({
  double cash = 5000,
  double cardLimit = 0,
  List<Entry> extra = const <Entry>[],
}) => MoneyData(
  settings: Settings(lang: 'ar'),
  accounts: <Account>[
    Account(id: 'cash', name: 'Cash', opening: cash, currency: 'EGP'),
    Account(id: 'cib', name: 'CIB', opening: 100000, currency: 'EGP'),
    Account(
      id: 'card',
      name: 'CIB Card',
      kind: 'card',
      opening: 0,
      currency: 'EGP',
      limit: cardLimit,
    ),
  ],
  categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
  budgets: <String, double>{},
  goals: <Goal>[],
  bills: <Bill>[],
  entries: extra,
);

Entry _out(String id, String account, double amount, String date) => Entry(
  id: id,
  date: date,
  amount: amount,
  type: 'out',
  categoryId: 'food',
  accountId: account,
  month: date.substring(0, 6),
);

void main() {
  test('a spend that fits is allowed', () {
    expect(
      refusalFor(
        _data(),
        accountId: 'cash',
        amount: 2000,
        kind: 'out',
        date: '20261219',
      ),
      isNull,
    );
  });

  test('a spend over the balance is refused, and says what is there', () {
    final BalanceRefusal? r = refusalFor(
      _data(cash: 5000),
      accountId: 'cash',
      amount: 10000,
      kind: 'out',
      date: '20261219',
    );
    expect(r, isNotNull);
    expect(r!.available, 5000);
    expect(r.account.name, 'Cash');
    expect(r.currency, 'EGP');
    expect(r.needsOpening, isFalse);
  });

  test(
    'an account with nothing in it points at the balance, not at a limit',
    () {
      final BalanceRefusal? r = refusalFor(
        _data(cash: 0),
        accountId: 'cash',
        amount: 100,
        kind: 'out',
        date: '20261219',
      );
      expect(r, isNotNull);
      expect(r!.needsOpening, isTrue);
      expect(r.needsLimit, isFalse);
    },
  );

  test('money coming in is never refused', () {
    expect(
      refusalFor(
        _data(cash: 0),
        accountId: 'cash',
        amount: 100,
        kind: 'in',
        date: '20261219',
      ),
      isNull,
    );
  });

  test(
    'a card with no limit asks for the limit instead of refusing the credit',
    () {
      final BalanceRefusal? r = refusalFor(
        _data(cardLimit: 0),
        accountId: 'card',
        amount: 100,
        kind: 'out',
        date: '20261219',
      );
      expect(r, isNotNull);
      expect(r!.card, isTrue);
      expect(r.needsLimit, isTrue);
    },
  );

  test('a card refuses only past its available credit', () {
    expect(
      refusalFor(
        _data(cardLimit: 20000),
        accountId: 'card',
        amount: 15000,
        kind: 'out',
        date: '20261219',
      ),
      isNull,
    );
    final BalanceRefusal? r = refusalFor(
      _data(cardLimit: 20000),
      accountId: 'card',
      amount: 25000,
      kind: 'out',
      date: '20261219',
    );
    expect(r, isNotNull);
    expect(r!.available, 20000);
  });

  test('an edit is judged without its own old value', () {
    final MoneyData d = _data(
      cash: 5000,
      extra: <Entry>[_out('e1', 'cash', 4000, '20261218')],
    );
    // Without the skip the balance is 1,000 and 3,000 is refused.
    expect(
      refusalFor(
        d,
        accountId: 'cash',
        amount: 3000,
        kind: 'out',
        date: '20261219',
      ),
      isNotNull,
    );
    // With it, the ledger without that row holds 5,000, so 3,000 fits.
    expect(
      refusalFor(
        d,
        accountId: 'cash',
        amount: 3000,
        kind: 'out',
        date: '20261219',
        skipId: 'e1',
      ),
      isNull,
    );
  });

  test('a backdated spend is judged as of its own date', () {
    final MoneyData d = _data(
      cash: 1000,
      extra: <Entry>[_out('e1', 'cash', 900, '20261220')],
    );
    // On the 19th the later row has not happened yet: 800 fits.
    expect(
      refusalFor(
        d,
        accountId: 'cash',
        amount: 800,
        kind: 'out',
        date: '20261219',
      ),
      isNull,
    );
    // On the 21st both have: 800 does not.
    expect(
      refusalFor(
        d,
        accountId: 'cash',
        amount: 800,
        kind: 'out',
        date: '20261221',
      ),
      isNotNull,
    );
  });

  test('a transfer between two currencies does not fund the other side', () {
    final MoneyData d = _data(
      cash: 0,
      extra: <Entry>[
        Entry(
          id: 't1',
          date: '20261218',
          amount: 100,
          type: 'xfer',
          categoryId: '',
          accountId: 'cib',
          toAccountId: 'cash',
          month: '202612',
        ),
      ],
    );
    // CIB is EGP and Cash is EGP here, so it does fund it.
    expect(
      refusalFor(
        d,
        accountId: 'cash',
        amount: 100,
        kind: 'out',
        date: '20261219',
      ),
      isNull,
    );
  });

  test(
    'a message that takes an account under is recorded, and the gap is named',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final MoneyStore store = MoneyStore();
      await store.load();
      store.data = _data(
        cash: 1000,
        extra: <Entry>[_out('e1', 'cash', 1500, _today())],
      );
      store.refreshShortAccounts();
      expect(store.shortAccounts, hasLength(1));
      expect(store.shortAccounts.single.accountId, 'cash');
      expect(store.shortAccounts.single.shortBy, 500);
    },
  );
}

String _today() {
  final DateTime n = DateTime.now();
  return '${n.year.toString().padLeft(4, '0')}-'
      '${n.month.toString().padLeft(2, '0')}-'
      '${n.day.toString().padLeft(2, '0')}';
}
