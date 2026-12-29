/// The username rule, said while it is being broken rather than after.
///
/// The sign-up form used to accept anything into the field and only refuse it
/// when Create account was pressed, so a space in a username read as a form
/// that took it and then argued. This pumps the real page, opens the sign-up
/// form, types a space into the username, and checks the rule is on screen
/// before any button is pressed.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/signin_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  return s;
}

Future<void> _pump(WidgetTester tester, MoneyStore store, String lang) async {
  final MoneyStrings t = MoneyStrings(lang);
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: kFont,
        scaffoldBackgroundColor: Colors.transparent,
        colorScheme: ColorScheme.fromSeed(
          seedColor: kAccent,
          brightness: Brightness.dark,
        ),
      ),
      home: MoneyScope(
        palette: Palette.dark,
        strings: t,
        rtl: lang == 'ar',
        store: store,
        child: SignInPage(store: store, gate: true),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  for (final String lang in <String>['en', 'ar']) {
    testWidgets('a space in the username is answered while typing, $lang', (
      WidgetTester tester,
    ) async {
      final MoneyStore store = await _store();
      store.uiLang = lang;
      final MoneyStrings t = MoneyStrings(lang);
      await _pump(tester, store, lang);
      expect(tester.takeException(), isNull);

      // Into the sign-up form: the gate, then the form's own way from sign-in
      // to sign-up.
      await tester.tap(find.text(t.authContinueEmail).first);
      await tester.pump(const Duration(milliseconds: 400));
      final Finder signUp = find.text(t.authNewHere);
      expect(signUp, findsWidgets, reason: 'the sign-up entry is on the form');
      await tester.tap(signUp.first);
      await tester.pump(const Duration(milliseconds: 400));

      // The rule is not on screen before anything is typed.
      expect(find.text(t.authUserBad), findsNothing);

      final Finder user = find.byType(TextField).at(1);
      await tester.enterText(user, 'ahmed samir');
      await tester.pump(const Duration(milliseconds: 200));

      expect(
        find.text(t.authUserBad),
        findsOneWidget,
        reason: 'the field says the rule the moment it is broken',
      );

      // And a name that obeys the rule says nothing.
      await tester.enterText(user, 'ahmed.samir_99');
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text(t.authUserBad), findsNothing);
    });
  }
}
