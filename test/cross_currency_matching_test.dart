/// Two amounts are only the same money when they are the same currency.
///
/// Found by sweeping every site in the app that adds, subtracts or compares two
/// amounts, not from the audit's list: both of these compared a bare number to
/// a bare number and called it a match.
///
/// - A bill was marked paid by an expense at a shop with the bill's name and
///   the bill's number, in another currency. Sixty pounds at a shop called
///   iCloud is not a payment of a sixty dollar iCloud bill.
/// - Importing pending entries dropped one as a duplicate of another on the
///   same day, same amount, same merchant - even when the two were in
///   different currencies, which is two payments and not one.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

MoneyData _data({required List<Entry> entries}) => MoneyData(
  settings: Settings(currency: 'EGP', monthStart: 1),
  month: '2026-12',
  accounts: <Account>[
    Account(id: 'egp', name: 'CIB', opening: 10000, currency: 'EGP'),
    Account(id: 'usd', name: 'USD Wallet', opening: 900, currency: 'USD'),
  ],
  categories: <Category>[Category(id: 'bills', en: 'Bills', ar: 'فواتير')],
  budgets: <String, double>{},
  goals: <Goal>[],
  bills: <Bill>[
    Bill(id: 'b-usd', name: 'iCloud', amount: 60, day: 20, accountId: 'usd'),
    // A bill with no account yet: its money is the money of the app, pounds.
    // This is the case the account check above could not catch, because there
    // is no account to compare.
    Bill(id: 'b-none', name: 'Gym', amount: 60, day: 21),
  ],
  entries: entries,
);

Future<MoneyStore> _store(MoneyData data) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  s.data = data;
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Entry _row(String account, String merchant, double amount) => Entry(
    id: 'e-$account-$merchant',
    date: '2026-12-20',
    amount: amount,
    type: 'out',
    accountId: account,
    merchant: merchant,
    month: '2026-12',
  );

  test('a dollar expense does not pay a pound bill', () async {
    // The bill has no account, so its money is the app's money, pounds. A
    // sixty dollar gym payment is not a sixty pound gym bill paid.
    final MoneyStore store = await _store(
      _data(entries: <Entry>[_row('usd', 'Gym', 60)]),
    );
    final Bill gym = store.data.bills.firstWhere((Bill b) => b.id == 'b-none');
    expect(
      store.isBillPaid(gym, '2026-12'),
      isFalse,
      reason: 'sixty dollars is not sixty pounds',
    );
  });

  test('a pound expense does pay a pound bill', () async {
    final MoneyStore store = await _store(
      _data(entries: <Entry>[_row('egp', 'Gym', 60)]),
    );
    final Bill gym = store.data.bills.firstWhere((Bill b) => b.id == 'b-none');
    expect(store.isBillPaid(gym, '2026-12'), isTrue);
  });

  test('a dollar expense pays a dollar bill', () async {
    final MoneyStore store = await _store(
      _data(entries: <Entry>[_row('usd', 'iCloud', 60)]),
    );
    expect(store.isBillPaid(store.data.bills.first, '2026-12'), isTrue);
  });

  test('the same money in two accounts is two payments', () async {
    // The web app keys its own CSV import on the account, and this did not:
    // two pound payments of 60 at the same shop on the same day, one from each
    // account, are two rows - one was being dropped as a duplicate.
    final MoneyStore store = await _store(
      _data(
        entries: <Entry>[
          Entry(
            id: 'e-1',
            date: '2026-12-20',
            amount: 60,
            type: 'out',
            accountId: 'egp',
            merchant: 'iCloud',
            month: '2026-12',
          ),
        ],
      ),
    );
    // A second pound account, so the currency check cannot be what saves it.
    store.data.accounts.add(
      Account(id: 'egp2', name: 'Cash', opening: 500, currency: 'EGP'),
    );
    store.pendingEntries.add(
      Entry(
        id: 'p-1',
        date: '2026-12-20',
        amount: 60,
        type: 'out',
        accountId: 'egp2',
        merchant: 'iCloud',
        month: '2026-12',
      ),
    );
    final int landed = await store.importPending();
    expect(landed, 1, reason: 'a payment from another account is its own row');
    expect(store.data.entries.length, 2);
  });

  _transferGuard();

  test('two currencies of the same payment are not one duplicate', () async {
    final MoneyData d = _data(
      entries: <Entry>[
        Entry(
          id: 'e-1',
          date: '2026-12-20',
          amount: 60,
          type: 'out',
          accountId: 'egp',
          merchant: 'iCloud',
          month: '2026-12',
        ),
      ],
    );
    final MoneyStore store = await _store(d);
    store.pendingEntries.add(
      Entry(
        id: 'p-1',
        date: '2026-12-20',
        amount: 60,
        type: 'out',
        accountId: 'usd',
        merchant: 'iCloud',
        month: '2026-12',
      ),
    );
    final int landed = await store.importPending();
    expect(landed, 1, reason: 'the dollar payment is its own row');
    expect(store.data.entries.length, 2);
  });
}

/// The refusal behind the transfer picker.
///
/// The picker only offers accounts in the same currency, so a cross-currency
/// transfer cannot be made by hand - but a row can arrive another way, and the
/// store has to refuse it rather than move 200 pounds into a dollar account as
/// 200 dollars.
void _transferGuard() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a transfer across two currencies is refused, not written', () async {
    final MoneyStore store = await _store(
      _data(entries: <Entry>[]),
    );
    final bool written = await store.upsertEntry(
      Entry(
        id: 'x-1',
        date: '2026-12-10',
        amount: 200,
        type: 'xfer',
        accountId: 'egp',
        toAccountId: 'usd',
        month: '2026-12',
      ),
    );
    expect(written, isFalse);
    expect(store.data.entries, isEmpty, reason: 'nothing was written');
  });

  test('a transfer inside one currency is written', () async {
    final MoneyStore store = await _store(_data(entries: <Entry>[]));
    store.data.accounts.add(
      Account(id: 'egp2', name: 'Cash', opening: 500, currency: 'EGP'),
    );
    final bool written = await store.upsertEntry(
      Entry(
        id: 'x-2',
        date: '2026-12-10',
        amount: 200,
        type: 'xfer',
        accountId: 'egp',
        toAccountId: 'egp2',
        month: '2026-12',
      ),
    );
    expect(written, isTrue);
    expect(store.data.entries.length, 1);
  });
}
