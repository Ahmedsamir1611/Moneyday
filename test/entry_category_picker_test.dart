/// The category picker in the entry sheet.
///
/// The tester's walk: category is mandatory, and tapping a parent category's
/// name closed the sheet without choosing anything, leaving the field reading
/// "Choose a category" - only the small chevron expanded it. Anyone who did not
/// find the chevron could not record an expense.
///
/// The rule these cases hold: a parent row expands in place, a leaf selects and
/// closes, and no tap on a parent ever closes the sheet with nothing chosen.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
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
    settings: Settings(lang: 'en', currency: 'EGP', monthStart: 25),
    accounts: <Account>[
      Account(
        id: 'cib',
        name: 'CIB',
        kind: 'bank',
        currency: 'EGP',
        opening: 1000,
      ),
    ],
    // One parent with two children, and a second parent with none: the two
    // shapes a tap has to handle.
    categories: <Category>[
      Category(id: 'food', en: 'Food', ar: 'الأكل'),
      Category(id: 'groceries', en: 'Groceries', ar: 'بقالة', group: 'food'),
      Category(
        id: 'restaurants',
        en: 'Restaurants',
        ar: 'مطاعم',
        group: 'food',
      ),
      Category(id: 'home', en: 'Home', ar: 'البيت'),
    ],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[],
    entries: <Entry>[],
    month: '2026-12',
  );
  return s;
}

Widget _host(MoneyStore store) {
  final MoneyStrings t = MoneyStrings('en');
  return MaterialApp(
    home: MoneyScope(
      palette: Palette.light,
      strings: t,
      rtl: false,
      store: store,
      child: EntryPage(store: store, type: 'out', p: Palette.light, t: t),
    ),
  );
}

/// Opens the category sheet from the entry form.
Future<void> _openPicker(WidgetTester tester) async {
  await tester.tap(find.text('Choose a category'));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the sheet opens showing the parents, not their children', (
    WidgetTester tester,
  ) async {
    final MoneyStore s = await _store();
    await tester.pumpWidget(_host(s));
    await tester.pumpAndSettle();
    await _openPicker(tester);
    expect(find.text('Category'), findsOneWidget);
    expect(find.text('Food'), findsOneWidget);
    expect(find.text('Groceries'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('tapping a parent row expands it and the sheet stays open', (
    WidgetTester tester,
  ) async {
    final MoneyStore s = await _store();
    await tester.pumpWidget(_host(s));
    await tester.pumpAndSettle();
    await _openPicker(tester);
    await tester.tap(find.text('Food'));
    await tester.pumpAndSettle();
    expect(
      find.text('Groceries'),
      findsOneWidget,
      reason: 'the children are out',
    );
    expect(find.text('Restaurants'), findsOneWidget);
    expect(
      find.text('Category'),
      findsOneWidget,
      reason: 'the sheet never closed',
    );
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('a tap on a parent never closes the sheet with nothing chosen', (
    WidgetTester tester,
  ) async {
    final MoneyStore s = await _store();
    await tester.pumpWidget(_host(s));
    await tester.pumpAndSettle();
    await _openPicker(tester);
    await tester.tap(find.text('Food'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(
      find.text('Category'),
      findsOneWidget,
      reason: 'still open after two parents',
    );
    // The form behind the sheet still says "Choose a category": that is the
    // point - a parent tap chose nothing.
    expect(find.text('Choose a category'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('tapping a leaf selects it, names it on the field and closes', (
    WidgetTester tester,
  ) async {
    final MoneyStore s = await _store();
    await tester.pumpWidget(_host(s));
    await tester.pumpAndSettle();
    await _openPicker(tester);
    await tester.tap(find.text('Food'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Groceries'));
    await tester.pumpAndSettle();
    expect(find.text('Category'), findsNothing, reason: 'the sheet closed');
    expect(
      find.text('Groceries'),
      findsOneWidget,
      reason: 'the field shows the leaf',
    );
    expect(find.text('Choose a category'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('the chevron still expands without selecting', (
    WidgetTester tester,
  ) async {
    final MoneyStore s = await _store();
    await tester.pumpWidget(_host(s));
    await tester.pumpAndSettle();
    await _openPicker(tester);
    final Finder chevron = find.byIcon(Icons.chevron_right_rounded);
    expect(chevron, findsWidgets);
    await tester.tap(chevron.first);
    await tester.pumpAndSettle();
    expect(find.text('Groceries'), findsOneWidget);
    expect(
      find.text('Category'),
      findsOneWidget,
      reason: 'the sheet stayed open',
    );
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('with a field focused, one tap on the picker opens it', (
    WidgetTester tester,
  ) async {
    // The tester's fourth fault: with the keyboard up, the first tap on the
    // Category field only dismissed the keyboard and a second tap was needed.
    // Here the amount field takes focus first, then a single tap on the picker
    // must open the sheet.
    final MoneyStore s = await _store();
    await tester.pumpWidget(_host(s));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField).first);
    await tester.pumpAndSettle();
    expect(
      tester.testTextInput.isVisible,
      isTrue,
      reason: 'the keyboard is up',
    );

    await tester.tap(find.text('Choose a category'));
    await tester.pumpAndSettle();
    expect(find.text('Category'), findsOneWidget, reason: 'one tap was enough');
    await tester.pump(const Duration(seconds: 3));
  });
}
