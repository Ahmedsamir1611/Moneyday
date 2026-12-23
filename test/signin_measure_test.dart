/// Measures the sign-in form against the numbers the design side gave.
///
/// Run with SIGNIN_CAPTURE unset: this only prints, it does not capture.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/design/components.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/signin_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1092, 2400);
  tester.view.devicePixelRatio = 3;
  tester.view.padding = const FakeViewPadding(top: 132, bottom: 102);
  tester.view.viewPadding = const FakeViewPadding(top: 132, bottom: 102);
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore store = MoneyStore();
  await store.load();
  store.uiLang = 'en';
  store.data = MoneyData(
    settings: Settings(monthStart: 25),
    accounts: <Account>[Account(id: 'a1', name: 'CIB', currency: 'EGP')],
    categories: <Category>[],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[],
    entries: <Entry>[],
  );
  await (await SharedPreferences.getInstance())
      .setString(SignInPage.lastMethodKey, 'email');
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: MoneyScope(
        palette: Palette.dark,
        strings: MoneyStrings('en'),
        rtl: false,
        store: store,
        child: SignInPage(store: store, gate: true),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 400));
  await tester.tap(find.text('Continue with email'));
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('print the form geometry', (WidgetTester tester) async {
    if (Platform.environment['SIGNIN_MEASURE'] != '1') return;
    await _pump(tester);
    void show(String what, Finder f) {
      if (f.evaluate().isEmpty) {
        // ignore: avoid_print
        print('$what: not found');
        return;
      }
      final Rect r = tester.getRect(f.first);
      // ignore: avoid_print
      print('$what: top ${r.top.toStringAsFixed(1)} bottom '
          '${r.bottom.toStringAsFixed(1)} left ${r.left.toStringAsFixed(1)} '
          'height ${r.height.toStringAsFixed(1)}');
    }

    show('brand', find.byType(BrandMark));
    show('title', find.text('Sign in'));
    show('subtitle', find.text(
      'Your data is saved to your account and shows on any device',
    ));
    show('email label', find.text('EMAIL'));
    show('password label', find.text('PASSWORD'));
    show('forgot', find.text('Forgot password?'));
    show('create', find.text('New here? Create an account'));
    final Finder fields = find.byType(TextField);
    show('email field', fields.at(0));
    show('password field', fields.at(1));
    show('back icon', find.byIcon(Icons.arrow_back_rounded));
  });
}
