/// The Settings page was one merged accessibility node: a screen reader read
/// the whole page as a single long line, so a blind user could not move through
/// it, could not turn on Arabic, and could not reach the lock.
///
/// The page is now its own container with explicit children, and the controls
/// that had no node of their own - the two language rows and the lock button -
/// are labelled buttons.
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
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
  // A tall window so the whole page is laid out: the language rows sit at the
  // bottom of a list, and a list only builds what it can show.
  tester.view.physicalSize = const Size(1200, 3200);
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

  testWidgets('the controls are nodes of their own, by name', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    final MoneyStore store = await _store();
    await _pump(tester, store);

    // The ones a user needs to reach: the two languages, the appearance, and
    // the country and currency pickers.
    for (final String name in <String>['English', 'العربية', 'Light', 'Dark']) {
      expect(
        find.bySemanticsLabel(name),
        findsOneWidget,
        reason: '"$name" has a node of its own',
      );
    }
    final SemanticsNode arabic = tester.getSemantics(
      find.bySemanticsLabel('العربية'),
    );
    expect(
      arabic.hasFlag(SemanticsFlag.isButton),
      isTrue,
      reason: 'it can be pressed, not only read',
    );
    expect(arabic.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    handle.dispose();
  });

  testWidgets('the Arabic page is named in Arabic', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    final MoneyStore store = await _store(lang: 'ar');
    await _pump(tester, store);
    expect(find.bySemanticsLabel('العربية'), findsOneWidget);
    expect(find.bySemanticsLabel('English'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('pressing العربية in the tree switches the app', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    final MoneyStore store = await _store();
    await _pump(tester, store);
    final SemanticsNode arabic = tester.getSemantics(
      find.bySemanticsLabel('العربية'),
    );
    tester.binding.pipelineOwner.semanticsOwner!.performAction(
      arabic.id,
      SemanticsAction.tap,
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      store.uiLang,
      'ar',
      reason: 'a screen reader can change the language',
    );
    handle.dispose();
  });
}
