/// The two things this audit changed, held by a test each.
///
/// 1. The header's round buttons were announced twice by a screen reader
///    ("Assistant Assistant", "Profile Profile", "Hide figures. Hide figures"):
///    the label sat on a Semantics and again on the Tooltip inside it. The live
///    web build read exactly that out of its accessibility tree.
/// 2. A change the account refused was kept in the store and shown nowhere, so
///    the app looked saved until the next launch read the row it never wrote.
///    The Settings page now says it, with the server's own sentence.
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/components.dart';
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('each round button in the header is announced once', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    final MoneyStore store = await _store();
    await tester.pumpWidget(
      MaterialApp(
        home: MoneyScope(
          palette: Palette.dark,
          strings: MoneyStrings('en'),
          rtl: false,
          store: store,
          child: const Scaffold(
            body: Row(
              children: <Widget>[
                PrivacyButton(),
                AssistantButton(),
                ProfileButton(),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    final Map<Type, String> expected = <Type, String>{
      PrivacyButton: MoneyStrings('en').hideFigures,
      AssistantButton: MoneyStrings('en').assistantTitle,
      ProfileButton: MoneyStrings('en').profileTitle,
    };
    expected.forEach((Type type, String label) {
      final SemanticsNode node = tester.getSemantics(find.byType(type));
      expect(
        node.label,
        label,
        reason: '$type says its name once, not twice',
      );
      expect(
        node.getSemanticsData().hasAction(SemanticsAction.tap),
        isTrue,
        reason: '$type can still be pressed by a screen reader',
      );
    });
    handle.dispose();
  });

  testWidgets('a change the account refused is said on the Settings page', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final MoneyStore store = await _store();
    store.profileError =
        'You cannot disable or demote your own admin account.';
    await tester.pumpWidget(
      MaterialApp(
        home: MoneyScope(
          palette: Palette.dark,
          strings: MoneyStrings('en'),
          rtl: false,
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
    for (int i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(
      find.text(MoneyStrings('en').profileRefusedTitle),
      findsOneWidget,
      reason: 'the refusal is on the screen he made the change from',
    );
    expect(
      find.text('You cannot disable or demote your own admin account.'),
      findsOneWidget,
      reason: "the server's own sentence, not a paraphrase",
    );
  });
}
