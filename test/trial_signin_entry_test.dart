/// The trial entry as it exists on the real sign-in screen, not a stub of it.
///
/// The trial shipped twice without ever being in the built app because it sat
/// on a branch nobody compiled. This test pumps the actual [SignInPage] at the
/// phone's own width and takes the real way in: it finds the third control on
/// the screen, taps it, and checks the store came out of it in trial mode.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/signin_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(364, 800);
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(top: 26, bottom: 34);
  tester.view.viewPadding = const FakeViewPadding(top: 26, bottom: 34);
  addTearDown(tester.view.reset);
}

Future<void> _pumpSignIn(WidgetTester tester, MoneyStore store, String lang) async {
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
    testWidgets('the real sign-in screen offers a trial, and taking it enters one, $lang', (
      WidgetTester tester,
    ) async {
      _phone(tester);
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final MoneyStore store = MoneyStore();
      await store.load();
      store.uiLang = lang;
      final MoneyStrings t = MoneyStrings(lang);

      await _pumpSignIn(tester, store, lang);
      expect(tester.takeException(), isNull);

      // The two account ways in are there, and so is the third.
      final Finder trial = find.text(t.trialEnter);
      expect(trial, findsOneWidget, reason: 'the third control is on the screen');
      expect(find.text(t.trialEnterNote), findsOneWidget);
      expect(store.trial, isFalse, reason: 'nothing is in trial mode before the tap');

      // It is on screen, at the phone's width, and it is what a finger lands on.
      final Rect box = tester.getRect(trial);
      expect(box.width, greaterThan(80));
      expect(box.top, greaterThan(0));
      expect(box.bottom, lessThan(800));

      await tester.tap(trial);
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.takeException(), isNull);
      expect(store.trial, isTrue, reason: 'the tap is the trial, not a dead control');
    });
  }
}
