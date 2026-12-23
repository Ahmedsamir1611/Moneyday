/// A locked phone must say so.
///
/// When the ledger on the device is sealed and its key cannot open it, the rows
/// are still there - nothing was deleted - so the screen must not look like an
/// account with nothing in it. This is the line that says which of the two it
/// is, and it must appear only when it is true.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/home_screen_b.dart';
import 'package:shared_preferences/shared_preferences.dart';

MoneyData _data() => MoneyData(
  settings: Settings(monthStart: 25),
  month: '2026-12',
  accounts: <Account>[Account(id: 'a1', name: 'CIB', currency: 'EGP')],
  categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
  budgets: <String, double>{},
  goals: <Goal>[],
  bills: <Bill>[],
  entries: <Entry>[],
);

Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  s.data = _data();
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

  testWidgets('a locked ledger says so, in the app language', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store()..localLocked = true;
    await _pump(tester, store, 'en');
    expect(
      find.textContaining('locked and its key is not available'),
      findsOneWidget,
    );

    await _pump(tester, store, 'ar');
    expect(find.textContaining('مقفولة ومفتاحها مش متاح'), findsOneWidget);
  });

  testWidgets('an ordinary launch says nothing about a lock', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store();
    await _pump(tester, store, 'en');
    expect(find.textContaining('locked and its key'), findsNothing);
  });
}
