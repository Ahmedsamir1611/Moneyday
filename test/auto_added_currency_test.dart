/// The auto-added sheet lists entries the app wrote from bank messages, and the
/// list can hold two currencies at once: one message filed into a dollar wallet
/// sits beside one filed into a pound account. The figures were bare, so a 25
/// and a 60 in the same list read as the same kind of money.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/auto_added_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('each auto-added row says which currency it is in', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    await store.load();
    store.data = MoneyData(
      settings: Settings(currency: 'EGP', monthStart: 1),
      month: '2026-12',
      accounts: <Account>[
        Account(id: 'egp', name: 'CIB', opening: 10000, currency: 'EGP'),
        Account(id: 'usd', name: 'USD Wallet', opening: 900, currency: 'USD'),
      ],
      categories: <Category>[Category(id: 'bills', en: 'Bills', ar: 'فواتير')],
      budgets: <String, double>{},
      goals: <Goal>[],
      bills: <Bill>[],
      entries: <Entry>[
        Entry(
          id: 'e-egp',
          date: '2026-12-10',
          amount: 60,
          type: 'out',
          accountId: 'egp',
          merchant: 'Vodafone',
          month: '2026-12',
        ),
        Entry(
          id: 'e-usd',
          date: '2026-12-11',
          amount: 25,
          type: 'out',
          accountId: 'usd',
          merchant: 'iHerb',
          month: '2026-12',
        ),
      ],
    );
    // The two rows this sheet shows are the ones the SMS path wrote.
    // The map is the message's transaction key to the entry it wrote.
    store.sms.written['sms-1'] = 'e-egp';
    store.sms.written['sms-2'] = 'e-usd';

    await tester.pumpWidget(
      MaterialApp(
        home: MoneyScope(
          palette: Palette.dark,
          strings: MoneyStrings('en'),
          rtl: false,
          store: store,
          child: Scaffold(
            body: Builder(
              builder: (BuildContext ctx) => TextButton(
                onPressed: () => showAutoAddedSheet(ctx, store),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle(const Duration(milliseconds: 400));

    expect(find.textContaining('-60 EGP'), findsOneWidget);
    expect(find.textContaining('-25 USD'), findsOneWidget);
  });
}
