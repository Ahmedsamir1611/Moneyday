/// First run: a brand-new account landed on Home with a zero balance, no
/// accounts and nothing to tap, and the only way to make the first account was
/// to find the Accounts tab.
///
/// Home now carries the door: a card that says there are no accounts yet and a
/// button that opens the new-account form. It goes as soon as one exists.
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/home_screen_b.dart';
import 'package:shared_preferences/shared_preferences.dart';

MoneyData _data({required List<Account> accounts}) => MoneyData(
  settings: Settings(monthStart: 25),
  month: '2026-12',
  accounts: accounts,
  categories: <Category>[
    Category(id: 'food', en: 'Food', ar: 'الأكل'),
    Category(id: 'groceries', en: 'Groceries', ar: 'بقالة', group: 'food'),
  ],
  budgets: <String, double>{},
  goals: <Goal>[],
  bills: <Bill>[],
  entries: <Entry>[],
);

Future<MoneyStore> _store(MoneyData data) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  s.data = data;
  return s;
}

Future<void> _pump(
  WidgetTester tester,
  MoneyStore store, {
  String lang = 'en',
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: MoneyScope(
        palette: Palette.dark,
        strings: MoneyStrings(lang),
        rtl: lang == 'ar',
        store: store,
        child: Scaffold(
          body: HomeScreenB(
            store: store,
            onOpenActivity: () {},
            onSelectTab: (int i) {},
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('an account with no accounts is offered the first one', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store(
      _data(accounts: <Account>[]),
    );
    await _pump(tester, store);
    expect(find.text('No accounts yet'), findsOneWidget);
    expect(
      find.text('Add account'),
      findsOneWidget,
      reason: 'the card carries the button that opens the form',
    );
  });

  testWidgets('tapping the button opens the new-account form', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store(
      _data(accounts: <Account>[]),
    );
    await _pump(tester, store);
    await tester.tap(find.text('Add account'));
    await tester.pump(const Duration(milliseconds: 500));
    // The sheet is open: it has the name field and the same title.
    expect(find.byType(TextField), findsWidgets);
    expect(find.text('Add account'), findsWidgets);
  });

  testWidgets('the card goes the moment an account exists', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store(
      _data(accounts: <Account>[]),
    );
    await _pump(tester, store);
    expect(find.text('No accounts yet'), findsOneWidget);

    store.data.accounts.add(Account(id: 'a1', name: 'Cash', kind: 'cash'));
    await _pump(tester, store);
    expect(find.text('No accounts yet'), findsNothing);
    expect(
      find.text('Add account'),
      findsNothing,
      reason: 'and it never comes back once there is an account',
    );
  });

  testWidgets('an account with accounts never sees it', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store(
      _data(accounts: <Account>[Account(id: 'a1', name: 'CIB', kind: 'bank')]),
    );
    await _pump(tester, store);
    expect(find.text('No accounts yet'), findsNothing);
  });

  testWidgets('the Arabic card is Arabic', (WidgetTester tester) async {
    final MoneyStore store = await _store(
      _data(accounts: <Account>[]),
    );
    await _pump(tester, store, lang: 'ar');
    expect(find.text('لسه مفيش حسابات'), findsOneWidget);
    expect(find.text('أضف حساب'), findsOneWidget);
  });

  testWidgets('a screen reader finds the card and can press the button', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    final MoneyStore store = await _store(
      _data(accounts: <Account>[]),
    );
    await _pump(tester, store);

    // The card is its own node, and the button is a button with a name.
    expect(find.bySemanticsLabel('No accounts yet'), findsOneWidget);
    expect(find.bySemanticsLabel('Add account'), findsOneWidget);
    final SemanticsNode node = tester.getSemantics(
      find.bySemanticsLabel('Add account'),
    );
    expect(node.hasFlag(SemanticsFlag.isButton), isTrue);
    expect(
      node.getSemanticsData().hasAction(SemanticsAction.tap),
      isTrue,
      reason: 'a screen reader can press it, not only read it',
    );
    handle.dispose();
  });

  testWidgets('the Arabic card and button are named in Arabic', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    final MoneyStore store = await _store(
      _data(accounts: <Account>[]),
    );
    await _pump(tester, store, lang: 'ar');
    expect(find.bySemanticsLabel('لسه مفيش حسابات'), findsOneWidget);
    expect(find.bySemanticsLabel('أضف حساب'), findsOneWidget);
    handle.dispose();
  });

  // One condition, one screen: with no accounts at all, Home is the empty card
  // and the four actions. It used to show that card plus a full balance card
  // reading 0, 0, 0 over a cycle that did not exist - which is what he saw
  // after deleting his last account.
  testWidgets('with no accounts there is no balance card and no cycle', (
    WidgetTester tester,
  ) async {
    final MoneyStore s = await _store(_data(accounts: <Account>[]));
    await _pump(tester, s);
    expect(find.text('No accounts yet'), findsOneWidget);
    expect(find.text('BALANCE'), findsNothing, reason: 'no balance exists');
    expect(find.text('Day 18 of 31'), findsNothing);
    expect(find.text('Nothing spent this month yet'), findsNothing);
    expect(find.text('Expense'), findsOneWidget, reason: 'the actions stay');
    await tester.pump(const Duration(seconds: 3));
  });
}
