/// The account block on Settings: a centred header at the top that opens the
/// account's own page, and nothing about the account left behind on Settings.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/settings_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  s.data = MoneyData(
    settings: Settings(lang: 'en'),
    accounts: <Account>[Account(id: 'a1', name: 'Cash')],
    categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[],
    entries: <Entry>[],
  );
  return s;
}

Future<void> _pump(WidgetTester tester, MoneyStore store) async {
  tester.view.physicalSize = const Size(1200, 3600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final MoneyStrings t = MoneyStrings('en');
  await tester.pumpWidget(
    MaterialApp(
      home: MoneyScope(
        palette: Palette.light,
        strings: t,
        rtl: false,
        store: store,
        child: Builder(
          builder: (BuildContext c) => Scaffold(
            body: Center(
              child: SettingsButton(store: store),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byType(SettingsButton));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the account block is a header, not a row', (
    WidgetTester tester,
  ) async {
    final MoneyStore s = await _store();
    await _pump(tester, s);
    expect(find.text('Add your name'), findsWidgets);
    expect(find.text('Change password'), findsNothing,
        reason: 'it moved to the account page');
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('tapping it opens the account page', (WidgetTester tester) async {
    final MoneyStore s = await _store();
    await _pump(tester, s);
    await tester.tap(find.text('Add your name').first);
    await tester.pumpAndSettle();
    expect(find.text('Email'), findsOneWidget, reason: 'the page is open');
    await tester.pump(const Duration(seconds: 3));
  });
}
