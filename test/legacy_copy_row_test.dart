/// The Settings copy row has three states, and the one that matters most is
/// the phone that has nothing to copy: a fresh install never ran the old
/// build, so there is no document to save. Offering a button there offers a
/// button that can only fail, on the screen where he goes to check his data is
/// safe.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/settings_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _store({String lang = 'en'}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  s.data = MoneyData(
    settings: Settings(lang: lang),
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
  await tester.pumpWidget(
    MaterialApp(
      home: MoneyScope(
        palette: Palette.dark,
        strings: MoneyStrings(store.uiLang),
        rtl: store.uiLang == 'ar',
        store: store,
        child: Builder(
          builder: (BuildContext c) => TextButton(
            onPressed: () => showSettingsPage(c, store: store),
            child: const Text('open settings'),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 200));
  await tester.tap(find.text('open settings'));
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a phone with no old document says so and offers no button', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store();
    store.legacyDocumentPresent = false;
    store.legacyExportPath = '';
    await _pump(tester, store);
    final MoneyStrings t = MoneyStrings('en');

    expect(find.text(t.legacyCopyNothing), findsOneWidget);
    expect(find.text(t.legacyCopyNone), findsNothing);
    expect(find.text(t.legacyCopyMake), findsNothing);
    expect(find.text(t.legacyCopyShare), findsNothing);
    expect(find.text(t.legacyCopyRestore), findsNothing);
  });

  testWidgets('a document with no copy yet offers only making one', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store();
    store.legacyDocumentPresent = true;
    store.legacyExportPath = '';
    await _pump(tester, store);
    final MoneyStrings t = MoneyStrings('en');

    expect(find.text(t.legacyCopyNone), findsOneWidget);
    expect(find.text(t.legacyCopyMake), findsOneWidget);
    expect(find.text(t.legacyCopyShare), findsNothing);
    // Nothing to restore from until a copy exists.
    expect(find.text(t.legacyCopyRestore), findsNothing);
  });

  testWidgets('a made copy offers sending it and restoring it', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store();
    store.legacyDocumentPresent = true;
    store.legacyExportPath = '/files/backups/moneyday-before-supabase.json';
    store.legacyExportAt = DateTime(2026, 12, 19, 4, 12);
    await _pump(tester, store);
    final MoneyStrings t = MoneyStrings('en');

    expect(find.text(t.legacyCopyShare), findsOneWidget);
    expect(find.text(t.legacyCopyRestore), findsOneWidget);
    expect(find.text(t.legacyCopyMake), findsNothing);
    // The date of the copy is on screen, in the month-name form.
    expect(find.textContaining('Dec'), findsOneWidget);
  });
}
