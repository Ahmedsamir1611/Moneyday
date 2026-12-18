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
  final String day =
      '$month-${DateTime.now().day.toString().padLeft(2, '0')}';
  return MoneyData(
    settings: Settings(monthStart: 1),
    month: month,
    accounts: <Account>[
      Account(id: 'a1', name: 'CIB', opening: 12500, currency: 'EGP'),
      Account(id: 'a2', name: 'Cash', opening: 300, currency: toCurrency),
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

Future<void> _pump(WidgetTester tester, MoneyData data, {String lang = 'en'}) async {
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

  testWidgets('a transfer row names where the money went', (
    WidgetTester tester,
  ) async {
    await _pump(tester, _data());
    expect(find.text('Transfer'), findsOneWidget);
    // One line, both ends: the row used to print only "CIB".
    expect(
      find.textContaining('CIB'),
      findsWidgets,
    );
    expect(
      find.textContaining('Cash'),
      findsOneWidget,
      reason: 'the destination account is on the row',
    );
    final String line = tester
        .widgetList<Text>(find.textContaining('CIB'))
        .map((Text t) => t.data ?? '')
        .firstWhere((String s) => s.contains('Cash'));
    expect(line, contains('\u2192'), reason: 'an arrow between the two ends');
  });

  testWidgets('a transfer across two currencies says which one it is', (
    WidgetTester tester,
  ) async {
    await _pump(tester, _data(toCurrency: 'USD'));
    final Iterable<String> lines = tester
        .widgetList<Text>(find.textContaining('Cash'))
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
        .widgetList<Text>(find.textContaining('Cash'))
        .map((Text t) => t.data ?? '');
    expect(
      lines.any((String s) => s.contains('CIB') && s.contains('\u2192')),
      isTrue,
    );
  });
}
