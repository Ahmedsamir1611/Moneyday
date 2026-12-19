/// Home fills in rather than switching on.
///
/// He said the app is fast but nothing moves. The body of Home is now a
/// staggered list: each block arrives a beat after the one above it, capped so
/// a long screen is fully in within a fifth of a second.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/motion.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/home_screen_b.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  s.data = MoneyData(
    settings: Settings(lang: 'en'),
    accounts: <Account>[Account(id: 'a1', name: 'Cash', opening: 100)],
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

  testWidgets('Home arrives in staggered blocks, and settles', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store();
    tester.view.physicalSize = const Size(400, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: MoneyScope(
          palette: Palette.dark,
          strings: MoneyStrings('en'),
          rtl: false,
          store: store,
          child: HomeScreenB(
            store: store,
            onOpenActivity: () {},
            onSelectTab: (int _) {},
          ),
        ),
      ),
    );
    // Before the stagger has run, the blocks are there but not yet at full
    // strength: that is the animation, not a missing widget.
    await tester.pump();
    final int blocks = find.byType(StaggerIn).evaluate().length;
    expect(blocks, greaterThan(2), reason: 'the body is a staggered list');

    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(StaggerIn).evaluate().length, blocks);
  });
}
