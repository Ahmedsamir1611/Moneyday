/// The sign-in screen's structure: a method stack first, the email form behind
/// it, and no tabs anywhere.
///
/// What is checked here is the shape he asked for and the two rules that go with
/// it: the badge follows the method that actually signed him in, stored on the
/// phone, and the way back from the form is always there.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/legal_page.dart';
import 'package:moneyday/screens/signin_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  s.data = MoneyData(
    settings: Settings(monthStart: 25),
    accounts: <Account>[Account(id: 'a1', name: 'CIB', currency: 'EGP')],
    categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[],
    entries: <Entry>[],
  );
  return s;
}

Future<void> _pump(WidgetTester tester, MoneyStore store, String lang) async {
  await tester.pumpWidget(
    MaterialApp(
      home: MoneyScope(
        palette: Palette.dark,
        strings: MoneyStrings(lang),
        rtl: lang == 'ar',
        store: store,
        child: SignInPage(store: store, gate: true),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the first screen is the two methods, with no tabs and no form', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store();
    await _pump(tester, store, 'en');

    expect(find.text('Continue with email'), findsOneWidget);
    expect(find.text('Sign in'), findsNothing, reason: 'the form is not on the first screen');
    expect(find.text('PASSWORD'), findsNothing);
    expect(find.byType(TabBar), findsNothing, reason: 'no tabs anywhere');
    expect(find.byType(Tab), findsNothing);
    expect(find.text('Moneyday'), findsOneWidget);
    // The tagline, and the terms sentence with its two link words.
    expect(
      find.textContaining('Your data is saved to your account'),
      findsWidgets,
    );
    // The line is one paragraph with two real links in it, so the words are
    // found where they are and the sentence around them is not a plain Text.
    expect(find.textContaining('By continuing you agree to the'), findsOneWidget);
    expect(find.text('Terms'), findsOneWidget);
    expect(find.text('Privacy Policy'), findsOneWidget);
    // Apple has no build behind it, so it is not here at all.
    expect(find.textContaining('Apple'), findsNothing);
    expect(find.textContaining('or continue with'), findsNothing);
  });

  testWidgets('the email button opens the form, and the arrow goes back', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store();
    await _pump(tester, store, 'en');

    await tester.tap(find.text('Continue with email'));
    await tester.pump(const Duration(milliseconds: 300));

    // Field labels are upper case on this screen, as the design spec says.
    expect(find.text('EMAIL'), findsOneWidget);
    expect(find.text('PASSWORD'), findsOneWidget);
    expect(find.text('Forgot password?'), findsOneWidget);
    expect(find.text('Sign in'), findsWidgets);
    expect(find.text('New here? Create an account'), findsOneWidget);
    expect(find.text('Continue with email'), findsNothing);
    // The eye: the password can be read back before it is submitted.
    expect(find.byIcon(Icons.visibility_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.visibility_rounded));
    await tester.pump();
    expect(find.byIcon(Icons.visibility_off_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Continue with email'), findsOneWidget);
  });

  testWidgets('the create state is the same screen, not a second one', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store();
    await _pump(tester, store, 'en');
    await tester.tap(find.text('Continue with email'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('New here? Create an account'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Create account'), findsWidgets);
    expect(find.text('Already have an account? Sign in'), findsOneWidget);
    expect(find.text('New here? Create an account'), findsNothing);
  });

  testWidgets('each terms link opens its own page, and back returns', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store();
    await _pump(tester, store, 'en');

    // The words are spans inside one sentence, so they are tapped by position.
    await tester.tapOnText(find.textRange.ofSubstring('Terms'));
    await tester.pumpAndSettle();
    expect(find.byType(LegalPage), findsOneWidget);
    expect(find.textContaining('Moneyday is not a bank'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(LegalPage), findsNothing);
    expect(find.text('Continue with email'), findsOneWidget);

    await tester.tapOnText(find.textRange.ofSubstring('Privacy Policy'));
    await tester.pumpAndSettle();
    expect(find.byType(LegalPage), findsOneWidget);
    expect(
      find.textContaining('user1@example.com'),
      findsWidgets,
      reason: 'the contact address is in the privacy text',
    );
  });

  testWidgets('the badge sits on the method that signed him in last', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store();
    await SharedPreferences.getInstance().then(
      (SharedPreferences p) =>
          p.setString(SignInPage.lastMethodKey, 'email'),
    );
    await _pump(tester, store, 'en');

    expect(find.text('Last used'), findsOneWidget);
    // The email row is the one carrying it: it is the second method button.
    final Finder emailRow = find.ancestor(
      of: find.text('Continue with email'),
      matching: find.byType(Row),
    );
    expect(
      find.descendant(of: emailRow.first, matching: find.text('Last used')),
      findsOneWidget,
    );
  });

  testWidgets('Arabic says the same two things in Arabic', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store();
    await SharedPreferences.getInstance().then(
      (SharedPreferences p) =>
          p.setString(SignInPage.lastMethodKey, 'email'),
    );
    await _pump(tester, store, 'ar');

    expect(find.text('كمّل بالإيميل'), findsOneWidget);
    expect(find.text('آخر استخدام'), findsWidgets);
    expect(find.text('Continue with email'), findsNothing);
  });
}
