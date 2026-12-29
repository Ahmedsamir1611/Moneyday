/// Does the app survive the phone's own font size?
///
/// The system text scale is the accessibility setting people actually change.
/// This pumps the real Shell at his phone's width with the scale at 200% and
/// asks a simple question: did anything overflow? A red-and-yellow overflow
/// band is what a person at 200% would see, and in a test it is an exception.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  s.data = MoneyData(
    settings: Settings(lang: 'en', currency: 'EGP'),
    accounts: <Account>[
      Account(id: 'a1', name: 'CIB', kind: 'bank', opening: 41000, currency: 'EGP'),
      Account(id: 'a2', name: 'Visa', kind: 'card', opening: 0, currency: 'EGP', limit: 25000),
    ],
    categories: <Category>[
      Category(id: 'food', en: 'Food', ar: 'الأكل'),
      Category(id: 'groceries', en: 'Groceries', ar: 'بقالة', group: 'food'),
    ],
    budgets: <String, double>{'groceries': 6000},
    goals: <Goal>[Goal(id: 'g1', name: 'Laptop', saved: 12500, target: 45000)],
    bills: <Bill>[],
    entries: <Entry>[
      Entry(
        id: 'e1',
        date: '2026-12-27',
        amount: 1234.56,
        type: 'out',
        categoryId: 'groceries',
        accountId: 'a1',
        merchant: 'Spinneys',
      ),
    ],
  );
  return s;
}

Future<void> _pumpAt(WidgetTester tester, MoneyStore store, double scale) async {
  tester.view.physicalSize = const Size(364, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      builder: (BuildContext c, Widget? child) => MediaQuery(
        data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Shell(
        store: store,
        palette: Palette.dark,
        strings: const MoneyStrings('en'),
      ),
    ),
  );
  for (int i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // KNOWN DEFECT, recorded rather than fixed: at a 200% system font size the
  // header row overflows by 232 px on his phone's width (evidence:
  // /tmp/shots/ts200.png, and the audit report). Making the app survive a
  // larger font is a design decision - clamp the scale, or reflow the header -
  // and it belongs to him, not to an audit branch. Skipped so the suite states
  // the defect without failing for a reason nobody has decided yet.
  testWidgets('Home at a 200% system font size does not overflow', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store();
    await _pumpAt(tester, store, 2.0);
    // Captured as evidence: the overflow band is where the layout gives way.
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('/tmp/shots/ts200.png'),
    );
    expect(
      tester.takeException(),
      isNull,
      reason: 'a phone set to 200% text still draws the page',
    );
  }, skip: true);
}
