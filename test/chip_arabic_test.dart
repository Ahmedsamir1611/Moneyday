import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/automation.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/screens/automation_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The "Goes into" row, in Arabic, right to left: a bank with an account shows
/// a filled check, a bank without one shows a hollow circle. It must never show
/// a plus, which is the mark the Add a bank buttons use on the same page and
/// would read as "add an account" rather than "send this bank's messages here".
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'the unselected chip is a hollow circle in Arabic, never a plus',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        MoneyStore.kSession: 'account',
        MoneyStore.kAccounts: jsonEncode(<Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'a1',
            'name': 'CIB',
            'icon': 'assets/banks/cib.png',
          },
          <String, dynamic>{
            'id': 'a2',
            'name': 'Vodafone Cash',
            'icon': 'assets/banks/vodafone.png',
          },
        ]),
      });
      final MoneyStore store = MoneyStore();
      await store.load();
      store.uiLang = 'ar';
      // One bank points at its account; the other was never given one.
      final List<AutoBank> banks = store.auto.banks;
      expect(banks.length, greaterThanOrEqualTo(2));
      banks.first.accountId = 'a1';
      banks[1].accountId = '';

      final GlobalKey<NavigatorState> nav = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: nav,
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Builder(
              builder: (BuildContext ctx) => TextButton(
                onPressed: () => showAutomationPage(ctx, store: store),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();

      expect(
        find.byIcon(Icons.add_rounded),
        findsNothing,
        reason: 'a plus here reads as "add an account"',
      );
      expect(
        find.byIcon(Icons.radio_button_unchecked),
        findsWidgets,
        reason: 'the bank with no account shows a hollow selection circle',
      );
      expect(
        find.byIcon(Icons.check_rounded),
        findsWidgets,
        reason: 'the bank with an account shows a filled check',
      );
    },
  );
}
