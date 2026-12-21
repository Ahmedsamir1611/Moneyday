/// A budget group must not say the same figure twice.
///
/// A group with one limited child printed the child's own total above it, so
/// "Transport 280 of 700" sat over "Rides 280 of 700". The heading names the
/// group; the money is said once, on the row. A group that really adds up two
/// children keeps its own total.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/format.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/privacy.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/budget_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _fonts() async {
  const Map<String, List<String>> faces = <String, List<String>>{
    'Plex': <String>[
      'assets/fonts/IBMPlexSans-Regular.ttf',
      'assets/fonts/IBMPlexSans-Medium.ttf',
      'assets/fonts/IBMPlexSans-SemiBold.ttf',
      'assets/fonts/IBMPlexSans-Bold.ttf',
    ],
  };
  const String icons =
      '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  if (File(icons).existsSync()) {
    final FontLoader loader = FontLoader('MaterialIcons')
      ..addFont(
        File(icons).readAsBytes().then(
          (List<int> b) => ByteData.view(Uint8List.fromList(b).buffer),
        ),
      );
    await loader.load();
  }
  for (final MapEntry<String, List<String>> e in faces.entries) {
    final FontLoader loader = FontLoader(e.key);
    for (final String file in e.value) {
      loader.addFont(rootBundle.load(file));
    }
    await loader.load();
  }
}

MoneyData _data() => MoneyData(
  settings: Settings(monthStart: 1),
  month: '2026-12',
  accounts: <Account>[
    Account(id: 'bank', name: 'Current account', currency: 'EGP', opening: 1000),
  ],
  categories: <Category>[
    Category(id: 'transport', en: 'Transport', ar: 'مواصلات'),
    Category(id: 'ride', en: 'Rides', ar: 'مشاوير', group: 'transport'),
    Category(id: 'food', en: 'Food', ar: 'الأكل'),
    Category(id: 'groceries', en: 'Groceries', ar: 'بقالة', group: 'food'),
    Category(id: 'dining', en: 'Dining out', ar: 'أكل برة', group: 'food'),
  ],
  budgets: <String, double>{'ride': 700, 'groceries': 3500, 'dining': 1400},
  goals: <Goal>[],
  bills: <Bill>[],
  entries: <Entry>[
    Entry(
      id: 'r1',
      date: '2026-12-03',
      amount: 280,
      type: 'out',
      categoryId: 'ride',
      accountId: 'bank',
      month: '2026-12',
    ),
    Entry(
      id: 'g1',
      date: '2026-12-04',
      amount: 1953,
      type: 'out',
      categoryId: 'groceries',
      accountId: 'bank',
      month: '2026-12',
    ),
    Entry(
      id: 'd1',
      date: '2026-12-05',
      amount: 990,
      type: 'out',
      categoryId: 'dining',
      accountId: 'bank',
      month: '2026-12',
    ),
  ],
);

Future<void> _pump(WidgetTester tester, MoneyData data) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore store = MoneyStore();
  await store.load();
  store.uiLang = 'en';
  store.lightTheme = false;
  store.data = data;
  FiguresPrivacy.setForTest(false);
  addTearDown(() => FiguresPrivacy.setForTest(false));
  final MoneyStrings t = MoneyStrings(store.uiLang);
  final Palette p = Palette.dark;
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(useMaterial3: true, fontFamily: kFont),
      home: MoneyScope(
        palette: p,
        strings: t,
        rtl: t.ar,
        store: store,
        child: BudgetScreen(store: store),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 400));
}

int _count(WidgetTester tester, String text) => tester
    .widgetList<Text>(find.byType(Text))
    .where((Text w) => w.data == text)
    .length;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(_fonts);

  testWidgets('a group with one limited child prints its figures once', (
    WidgetTester tester,
  ) async {
    await _pump(tester, _data());
    // The child row: "280 of 700", and the 700 under it.
    expect(
      _count(tester, formatMoney(280)),
      1,
      reason: 'the group total repeated the row above it',
    );
    expect(_count(tester, formatMoney(700)), 1);
    // The heading is still there, naming the group the row belongs to.
    expect(find.text('Transport'), findsOneWidget);
    expect(find.text('Rides'), findsOneWidget);
  });

  testWidgets('a group that adds up two children keeps its own total', (
    WidgetTester tester,
  ) async {
    await _pump(tester, _data());
    // 3,500 + 1,400 at the Food heading, and neither child says 4,900.
    expect(_count(tester, formatMoney(4900)), 1);
    expect(find.text('Food'), findsOneWidget);
    expect(_count(tester, formatMoney(3500)), 1);
    expect(_count(tester, formatMoney(1400)), 1);
  });

  testWidgets('the figures still add up to the whole plan', (
    WidgetTester tester,
  ) async {
    await _pump(tester, _data());
    // 700 + 3,500 + 1,400 budgeted, 280 + 1,953 + 990 spent.
    expect(_count(tester, '${formatMoney(5600)} EGP'), 1);
    expect(_count(tester, '${formatMoney(3223)} EGP'), 1);
    expect(_count(tester, formatMoney(2377)), 1);
  });
}
