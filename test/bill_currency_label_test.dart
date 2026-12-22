/// A bill is paid from an account, and the amount is that account's money.
///
/// The audit's item 18: a bill has no currency field. It does not need one -
/// the account it is filed against is what makes its 500 pounds or 60 dollars,
/// and the pay sheet already refuses an account in a different currency. What
/// was wrong was the word beside the figure: the bills hero, the pay sheet's
/// amount field and its paid rows all printed a fixed "EGP" / "ج.م", so a bill
/// on a dollar wallet was labelled in pounds in three places.
///
/// This is the test that would have caught it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/bills_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A pound account and a dollar wallet, one bill on each.
MoneyData _data({String display = 'EGP'}) => MoneyData(
  settings: Settings(currency: display, monthStart: 1),
  month: '2026-12',
  accounts: <Account>[
    Account(id: 'egp', name: 'CIB', opening: 10000, currency: 'EGP'),
    Account(id: 'usd', name: 'USD Wallet', opening: 900, currency: 'USD'),
  ],
  categories: <Category>[Category(id: 'bills', en: 'Bills', ar: 'فواتير')],
  budgets: <String, double>{},
  goals: <Goal>[],
  bills: <Bill>[
    Bill(
      id: 'b-egp',
      name: 'Internet',
      amount: 450,
      day: 5,
      sub: true,
      accountId: 'egp',
    ),
    Bill(id: 'b-usd', name: 'iCloud', amount: 60, day: 20, accountId: 'usd'),
  ],
  entries: <Entry>[],
);

Future<MoneyStore> _store(MoneyData data) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  s.data = data;
  return s;
}

Future<void> _pumpBills(WidgetTester tester, MoneyStore store) async {
  await tester.pumpWidget(
    MaterialApp(
      home: MoneyScope(
        palette: Palette.dark,
        strings: MoneyStrings('en'),
        rtl: false,
        store: store,
        child: Scaffold(body: BillsScreen(store: store)),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('two currencies of bills are never added', () {
    final MoneyData d = _data();
    expect(d.moneyCurrency, 'EGP');
    final Map<String, double> byCur = d.billsByCurrency(d.bills);
    expect(byCur['EGP'], 450);
    expect(byCur['USD'], 60);
    // The bill on the dollar wallet is a dollar bill, not a pound one.
    expect(d.currencyOfBill(d.bills[1]), 'USD');
    expect(d.currencyOfBill(d.bills[0]), 'EGP');
    // And it can only be paid from a dollar account.
    expect(d.accountsForBill(d.bills[1]).map((Account a) => a.id), <String>[
      'usd',
    ]);
  });

  testWidgets('the hero totals one currency and names the other', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store(_data());
    await _pumpBills(tester, store);

    // 450, not 510: the dollar bill is not added to the pounds. The figure is
    // on the hero and on the pound bill's own row.
    expect(find.text('450'), findsNWidgets(2));
    expect(find.text('510'), findsNothing);
    // The hero says which currency it is in...
    expect(find.textContaining('450 EGP'), findsWidgets);
    // ...the dollar bill's own row says so, as its whole text, so the row
    // itself is what is being read and not the sentence below it...
    expect(find.text('60 USD'), findsOneWidget);
    // ...and the rest of the bills are named below it.
    expect(
      find.textContaining('Another 60 USD of bills is in another currency'),
      findsOneWidget,
    );
  });

  testWidgets('a dollar hero says dollars', (WidgetTester tester) async {
    // The case the fixed label got wrong: he set the display to USD and holds
    // dollars, so the money is dollars - and the old code printed "EGP" beside
    // a figure that was dollars. This is the assertion that fails on it.
    final MoneyStore store = await _store(_data(display: 'USD'));
    await _pumpBills(tester, store);

    // The hero prints the figure and its currency as two texts, so the badge
    // is what is read here: "USD" beside a dollar figure, and no bare "EGP"
    // anywhere on the screen.
    expect(find.text('USD'), findsOneWidget);
    expect(
      find.text('EGP'),
      findsNothing,
      reason: 'the fixed label put "EGP" beside a dollar total',
    );
    // 60, not 510: the pound bill is not added to the dollars.
    expect(find.text('60'), findsNWidgets(2));
    // And it is named instead, with its own currency - on the sentence below
    // the hero and on the pound bill's own row.
    expect(
      find.textContaining('450 EGP'),
      findsNWidgets(2),
      reason: 'the pound bill is named as the one that is not counted',
    );
  });

  testWidgets('paying is one tap, and it marks the period paid', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store(_data());
    await _pumpBills(tester, store);

    // The dollar bill's own Pay control: the second row, sorted by day.
    await tester.tap(find.text('Pay').last);
    await tester.pump(const Duration(milliseconds: 400));

    // No sheet any more: no amount field, no date, no account picker. The row
    // itself says it is paid, and the same control takes it back.
    expect(
      find.textContaining('(USD)'),
      findsNothing,
      reason: 'the sheet that asked for an amount in a currency is gone',
    );
    expect(
      find.text('Paid'),
      findsWidgets,
      reason: 'the row marks the period paid on the tap',
    );
    final Bill usd = store.data.bills.firstWhere(
      (Bill b) => b.accountId == 'usd',
    );
    expect(store.isBillPaid(usd, '2026-12'), isTrue);

    await tester.tap(find.text('Paid').last);
    await tester.pump(const Duration(milliseconds: 400));
    final Bill back = store.data.bills.firstWhere(
      (Bill b) => b.accountId == 'usd',
    );
    expect(
      store.isBillPaid(back, '2026-12'),
      isFalse,
      reason: 'one tap takes it back',
    );
  });
}
