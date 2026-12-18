/// The three budget screen faults, each with the case that used to break.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/budget_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

MoneyData _data({
  required List<Category> categories,
  required Map<String, double> budgets,
  List<Entry> entries = const <Entry>[],
}) => MoneyData(
  settings: Settings(monthStart: 25),
  month: '2026-12',
  accounts: <Account>[Account(id: 'a1', name: 'Cash', kind: 'cash')],
  categories: categories,
  budgets: budgets,
  goals: <Goal>[],
  bills: <Bill>[],
  entries: entries,
);

Future<MoneyStore> _store(MoneyData data) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  s.data = data;
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a sub-category whose parent is missing is still a row', () {
    // Fault 1: the list was built by walking the main categories and taking
    // their children, so a category pointing at a parent that is not in the
    // list was dropped - and a screen with only those came up empty under a
    // header that still showed live totals.
    final MoneyData d = _data(
      categories: <Category>[
        Category(id: 'taxi', en: 'Taxi', ar: 'تاكسي', group: 'transport'),
        Category(id: 'food', en: 'Food', ar: 'الأكل'),
      ],
      budgets: <String, double>{'taxi': 900},
    );
    expect(d.leafCategories.map((Category c) => c.id).toList(), <String>[
      'taxi',
      'food',
    ]);
  });

  test('a parent and its child are not counted twice', () {
    // Fault 3: a limit left on Transport and one on its own Taxi child were
    // added together, so the same money was budgeted twice.
    final MoneyData d = _data(
      categories: <Category>[
        Category(id: 'transport', en: 'Transport', ar: 'مواصلات'),
        Category(id: 'taxi', en: 'Taxi', ar: 'تاكسي', group: 'transport'),
      ],
      budgets: <String, double>{'transport': 900, 'taxi': 900},
      entries: <Entry>[
        Entry(
          id: '1',
          date: '2026-12-02',
          amount: 300,
          type: 'out',
          categoryId: 'taxi',
          accountId: 'a1',
          month: '2026-12',
        ),
      ],
    );
    expect(d.budgetTotal, 900, reason: 'the child, once');
  });

  testWidgets('the header follows the typing, not only the save', (
    WidgetTester tester,
  ) async {
    // Fault 2: the hero and the group heads read the stored map, so they sat
    // still while he typed and he read it as a screen that was not listening.
    final MoneyData d = _data(
      categories: <Category>[
        Category(id: 'food', en: 'Food', ar: 'الأكل'),
        Category(id: 'groceries', en: 'Groceries', ar: 'بقالة', group: 'food'),
      ],
      budgets: <String, double>{'groceries': 1000},
    );
    final MoneyStore store = await _store(d);
    await tester.pumpWidget(
      MaterialApp(
        home: MoneyScope(
          palette: Palette.dark,
          strings: MoneyStrings('en'),
          rtl: false,
          store: store,
          child: Scaffold(body: BudgetScreen(store: store)),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('1,000'), findsWidgets);

    await tester.tap(find.text('Edit'));
    await tester.pump(const Duration(milliseconds: 300));

    final Finder field = find.byType(TextField).last;
    await tester.enterText(field, '2500');
    await tester.pump(const Duration(milliseconds: 200));

    expect(
      find.textContaining('2,500'),
      findsWidgets,
      reason: 'the header moved with the typing',
    );
  });
}
