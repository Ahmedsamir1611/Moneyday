/// A transfer row names both ends, and says which currency when they differ.
///
/// He reported a transfer drawn as "Transfer / CIB - 18:36 / 200": the source
/// account, no destination, and a bare figure. The money moved correctly, so
/// this was the record and not the arithmetic. The destination is on the entry
/// already, so the row can print it without looking anything up, and the
/// currency has to be named because two accounts can hold two currencies and a
/// bare 200 could be either.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/entry_search.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/activity_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

MoneyData _data({String toCurrency = 'EGP'}) {
  final String month =
      '${DateTime.now().year.toString().padLeft(4, '0')}-'
      '${DateTime.now().month.toString().padLeft(2, '0')}';
  final String day = '$month-${DateTime.now().day.toString().padLeft(2, '0')}';
  return MoneyData(
    settings: Settings(monthStart: 1),
    month: month,
    accounts: <Account>[
      Account(id: 'a1', name: 'CIB', opening: 12500, currency: 'EGP'),
      // His two accounts: both of the kind cash, and neither of them named
      // for its kind. A row that printed the kind would say "CIB -> Cash".
      Account(id: 'a2', name: 'Wallet', opening: 300, currency: toCurrency),
    ],
    categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[],
    entries: <Entry>[
      Entry(
        id: 't-1',
        date: day,
        amount: 200,
        type: 'xfer',
        accountId: 'a1',
        toAccountId: 'a2',
        month: month,
        time: '18:36',
      ),
    ],
  );
}

Future<void> _pump(
  WidgetTester tester,
  MoneyData data, {
  String lang = 'en',
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore store = MoneyStore();
  await store.load();
  store.data = data;
  await tester.pumpWidget(
    MaterialApp(
      home: MoneyScope(
        palette: Palette.light,
        strings: MoneyStrings(lang),
        rtl: lang == 'ar',
        store: store,
        child: Scaffold(body: ActivityScreen(store: store)),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the arrow follows the names: Latin reads right, Arabic reads left', () {
    final MoneyData latin = _data();
    final Entry t = latin.entries.first;
    final String line = entryAccountLine(latin, t, const MoneyStrings('ar'));
    expect(line, contains('CIB \u2192 Wallet'));

    // The same transfer between two Arabic-named accounts: now the line is read
    // right to left and the arrow mirrors with it.
    final MoneyData arabic = MoneyData(
      settings: Settings(monthStart: 1),
      month: latin.month,
      accounts: <Account>[
        Account(id: 'a1', name: 'البنك', opening: 0, currency: 'EGP'),
        Account(id: 'a2', name: 'المحفظة', opening: 0, currency: 'EGP'),
      ],
      categories: <Category>[],
      budgets: <String, double>{},
      goals: <Goal>[],
      bills: <Bill>[],
      entries: <Entry>[
        Entry(
          id: 't-1',
          date: t.date,
          amount: 200,
          type: 'xfer',
          accountId: 'a1',
          toAccountId: 'a2',
          month: latin.month,
          time: '18:36',
        ),
      ],
    );
    final String arLine = entryAccountLine(
      arabic,
      arabic.entries.first,
      const MoneyStrings('ar'),
    );
    expect(arLine, contains('البنك \u2190 المحفظة'));
  });

  testWidgets('a transfer row names where the money went', (
    WidgetTester tester,
  ) async {
    await _pump(tester, _data());
    expect(find.text('Transfer'), findsOneWidget);
    // One line, both ends: the row used to print only "CIB".
    expect(find.textContaining('CIB'), findsWidgets);
    expect(
      find.textContaining('Wallet'),
      findsOneWidget,
      reason: 'the destination account is on the row',
    );
    final String line = tester
        .widgetList<Text>(find.textContaining('CIB'))
        .map((Text t) => t.data ?? '')
        .firstWhere((String s) => s.contains('Wallet'));
    expect(line, contains('\u2192'), reason: 'an arrow between the two ends');
    expect(
      line,
      contains('CIB \u2192 Wallet'),
      reason: 'named by account, not by kind',
    );
    expect(
      line,
      isNot(contains('Cash')),
      reason: 'the kind is not an account name',
    );
  });

  testWidgets('a transfer across two currencies says which one it is', (
    WidgetTester tester,
  ) async {
    await _pump(tester, _data(toCurrency: 'USD'));
    final Iterable<String> lines = tester
        .widgetList<Text>(find.textContaining('Wallet'))
        .map((Text t) => t.data ?? '');
    final String line = lines.firstWhere((String s) => s.contains('CIB'));
    expect(
      line,
      contains('USD'),
      reason: 'the destination currency is named, so 200 is not ambiguous',
    );
  });

  testWidgets('a transfer in Arabic still names both ends', (
    WidgetTester tester,
  ) async {
    await _pump(tester, _data(toCurrency: 'USD'), lang: 'ar');
    final Iterable<String> lines = tester
        .widgetList<Text>(find.textContaining('Wallet'))
        .map((Text t) => t.data ?? '');
    expect(
      lines.any((String s) => s.contains('CIB') && s.contains('Wallet')),
      isTrue,
      reason: 'both ends are still on the line in Arabic',
    );
    // The arrow follows the direction the NAMES are written, not the language
    // of the screen. CIB and Wallet are Latin, so inside an Arabic screen they
    // are still read left to right and the arrow keeps pointing right.
    expect(
      lines.any((String s) => s.contains('CIB \u2192 Wallet')),
      isTrue,
      reason: 'two Latin names read left to right on an Arabic screen',
    );
  });
}
