/// An icon with no words announces as an empty button. Every icon-only control
/// the tester tried carried no label.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/components.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/settings_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrap(MoneyStore store, String lang, Widget child) {
  final MoneyStrings t = MoneyStrings(lang);
  return MaterialApp(
    home: MoneyScope(
      palette: Palette.light,
      strings: t,
      rtl: t.ar,
      store: store,
      child: Scaffold(body: Center(child: child)),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the gear announces what it does', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    await store.load();
    final SemanticsHandle handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _wrap(
        store,
        'en',
        Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SettingsButton(store: store),
          ],
        ),
      ),
    );
    await tester.pump();
    expect(find.bySemanticsLabel('Settings'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Automation'),
      findsNothing,
      reason: 'the automation door is gone from the app',
    );
    handle.dispose();
  });

  testWidgets('a pill button with a label is a button, not an empty one', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    await store.load();
    final SemanticsHandle handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _wrap(
        store,
        'ar',
        const PillButton(icon: Icons.add_rounded, semanticLabel: 'إضافة'),
      ),
    );
    await tester.pump();
    expect(find.bySemanticsLabel('إضافة'), findsOneWidget);
    handle.dispose();
  });
}
