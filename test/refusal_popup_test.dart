/// A refusal is a popup, not a line under the form.
///
/// The tester's report: "Not enough in Cash. It holds 130 EGP." sat as a small
/// red line under the account field, easy to miss and easy to read as a note
/// rather than as the answer to the tap. It now arrives in the middle of the
/// screen, with the reason in full and one button, and the page behind it keeps
/// everything he typed.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/motion.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/entry_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  MoneyStore.pushOverride = () async => null;
  MoneyStore.refreshOverride = () async => null;
  s.data = MoneyData(
    settings: Settings(lang: 'en', currency: 'EGP', monthStart: 1),
    accounts: <Account>[
      Account(
        id: 'a1',
        name: 'Cash',
        kind: 'cash',
        currency: 'EGP',
        opening: 130,
      ),
    ],
    categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[],
    entries: <Entry>[],
    month: '2026-12',
  );
  return s;
}

Widget _host(MoneyStore store, {Entry? entry, bool ar = false}) {
  final MoneyStrings t = MoneyStrings(ar ? 'ar' : 'en');
  return MaterialApp(
    home: MoneyScope(
      palette: Palette.light,
      strings: t,
      rtl: ar,
      store: store,
      child: EntryPage(
        store: store,
        type: 'out',
        entry: entry,
        p: Palette.light,
        t: t,
      ),
    ),
  );
}

/// A movement of 200 out of Cash, which holds 130: the refusal he photographed.
Entry _overdraft() => Entry(
  id: 'e1',
  date: '2026-12-20',
  // 200 out of an account holding 130.
  amount: 200,
  type: 'out',
  categoryId: 'food',
  accountId: 'a1',
  month: '2026-12',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    MoneyStore.pushOverride = null;
    MoneyStore.refreshOverride = null;
  });

  testWidgets('a refused movement comes back as a popup with the reason', (
    WidgetTester tester,
  ) async {
    final MoneyStore s = await _store();
    await tester.pumpWidget(_host(s, entry: _overdraft()));
    await tester.pumpAndSettle();

    // The save button is the check in the top bar, not a labelled button.
    await tester.tap(find.byIcon(Icons.check_rounded));
    // Two frames: the refusal is raised on the first and the popup is built on
    // the next, still inside its 180ms entrance.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));

    // The popup, mid-motion: it is there, and it is animating in.
    expect(find.text('Not saved'), findsOneWidget);
    expect(
      find.text('Not enough in Cash. It holds 130 EGP.'),
      findsOneWidget,
      reason: 'the reason in full, in the middle of the screen',
    );
    expect(
      find.byType(ScaleTransition),
      findsWidgets,
      reason: 'it arrives with the app motion, not by cutting in',
    );
    expect(kDialogIn.inMilliseconds, lessThan(250), reason: 'and it is quick');

    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    // The page is still there, holding what he entered.
    expect(find.text('Not saved'), findsNothing);
    expect(find.byType(EntryPage), findsOneWidget);
    expect(find.text('200'), findsWidgets, reason: 'the amount is still his');
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('the Arabic popup says the reason in Arabic', (
    WidgetTester tester,
  ) async {
    final MoneyStore s = await _store();
    s.uiLang = 'ar';
    await tester.pumpWidget(_host(s, entry: _overdraft(), ar: true));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.check_rounded));
    await tester.pumpAndSettle();

    expect(find.text('مش اتحفظ'), findsOneWidget);
    expect(find.text('حسناً'), findsOneWidget);
    expect(
      find.textContaining('مفيش رصيد كفاية في Cash'),
      findsOneWidget,
      reason: 'the reason is the app\'s own sentence, in Arabic',
    );
    await tester.tap(find.text('حسناً'));
    await tester.pumpAndSettle();
    expect(find.byType(EntryPage), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });
}
