/// A transfer between two of his accounts is not an expense, is not income, and
/// is not filed under a category he never chose.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/design/components.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/taxonomy.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a numbered category in a web row is an id, not a position', () {
    // His categories: ids 1..134 as numbers written down, with '44' being
    // Uncategorized, and the app's own tree behind them where position 44 is
    // Laundry.
    final List<Category> cats = <Category>[
      for (int i = 0; i < 134; i++)
        Category(
          id: '$i',
          en: i == 44 ? 'Uncategorized' : 'Category $i',
          ar: i == 44 ? 'غير مصنف' : 'تصنيف $i',
          group: 'life',
        ),
      for (final CatSeed s in kCategoryTree)
        Category(id: s.id, en: s.en, ar: s.ar, group: s.parent, icon: s.icon),
    ];
    expect(cats[44].id, '44');
    expect(cats[44].en, 'Uncategorized');

    final Entry? e = Entry.fromRow(<dynamic>[
      2,
      '20261129',
      2,
      50000,
      44,
      'a2',
      'Withdrawal',
      'a1',
      '',
      '18:37',
      '',
    ], cats);
    expect(e, isNotNull);
    expect(e!.isTransfer, isTrue);
    expect(e.categoryId, '44', reason: 'the id he has, not the position');
    expect(e.amount, 500);
  });

  test('a transfer is not counted as spending, on either side', () {
    final MoneyData d = MoneyData(
      accounts: <Account>[
        Account(id: 'a1', name: 'Cash', kind: 'cash'),
        Account(id: 'a2', name: 'HSBC', kind: 'bank'),
      ],
      entries: <Entry>[
        Entry(
          id: '1',
          date: '2026-11-29',
          amount: 500,
          type: 'xfer',
          categoryId: '',
          accountId: 'a2',
          toAccountId: 'a1',
          month: '2026-11',
        ),
        Entry(
          id: '2',
          date: '2026-11-29',
          amount: 300,
          type: 'out',
          categoryId: '44',
          accountId: 'a2',
          month: '2026-11',
        ),
      ],
      month: '2026-11',
      settings: Settings(),
      categories: <Category>[],
      budgets: <String, double>{},
      goals: <Goal>[],
      bills: <Bill>[],
    );
    expect(d.monthEntries.length, 1, reason: 'only the real expense');
    expect(d.spent, 300);
    expect(d.income, 0);
  });

  testWidgets('a transfer row draws the transfer arrows, not a category mark', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    await store.load();
    await tester.pumpWidget(
      MaterialApp(
        home: MoneyScope(
          palette: Palette.dark,
          strings: MoneyStrings('en'),
          rtl: false,
          store: store,
          child: Scaffold(
            body: MoneyRow(
              title: 'Transfer',
              sub: 'HSBC · 18:37',
              amount: '500',
              isIncome: false,
              neutral: true,
            ),
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.swap_horiz_rounded), findsOneWidget);
    expect(find.text('-500'), findsNothing, reason: 'no minus on a transfer');
    expect(find.text('500'), findsOneWidget);
  });
}
