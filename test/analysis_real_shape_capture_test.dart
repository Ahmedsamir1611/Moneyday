/// Analysis drawn on the shape of a real year, not on one expense.
///
/// The other captures say whether the parts are there. This one says whether
/// the screen holds together when money moved on most days for twelve months,
/// across two accounts and six categories: whether the line, the fill and the
/// scale still read, whether the breakdown has more than one row, and whether
/// the hero's comparison line is true against a year that has a previous year.
///   ANALYSIS_CAPTURE=1 flutter test test/analysis_real_shape_capture_test.dart --update-goldens
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/period.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/analysis_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _fonts() async {
  const Map<String, List<String>> faces = <String, List<String>>{
    'Plex': <String>[
      'assets/fonts/IBMPlexSans-Regular.ttf',
      'assets/fonts/IBMPlexSans-Medium.ttf',
      'assets/fonts/IBMPlexSans-SemiBold.ttf',
      'assets/fonts/IBMPlexSans-Bold.ttf',
    ],
    'PlexArabic': <String>[
      'assets/fonts/IBMPlexSansArabic-Regular.ttf',
      'assets/fonts/IBMPlexSansArabic-Medium.ttf',
      'assets/fonts/IBMPlexSansArabic-SemiBold.ttf',
      'assets/fonts/IBMPlexSansArabic-Bold.ttf',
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

/// A year the way his looks: a salary at the start of each period, a handful of
/// spending on most days, a big grocery shop, the odd large purchase, and two
/// accounts - the bank and the cash in his pocket.
MoneyData _year() {
  // Deterministic, so the goldens do not drift between runs.
  int seed = 20261223;
  int next(int mod) {
    seed = (seed * 1103515245 + 12345) & 0x7fffffff;
    return seed % mod;
  }

  const List<String> cats = <String>[
    'groceries',
    'food',
    'transport',
    'bills',
    'shopping',
    'health',
  ];
  final List<Entry> rows = <Entry>[];
  int n = 0;

  // Twelve periods ending on 24 Dec 2026, plus the twelve before them so the
  // comparison has a real figure on both sides.
  for (int back = 23; back >= 0; back--) {
    final String key = shiftPeriodKey('2026-11', -back);
    rows.add(
      Entry(
        id: 'in${n++}',
        date: dateAtPeriodDay(key, 25, 1),
        amount: 15000,
        type: 'in',
        categoryId: '',
        accountId: 'a1',
        merchant: 'Salary',
      ),
    );
    // Money that arrived with no source named, which is how a plain transfer
    // lands: it must read as income, not as a category.
    if (back % 6 == 0) {
      rows.add(
        Entry(
          id: 'in${n++}',
          date: dateAtPeriodDay(key, 25, 12),
          amount: 2000,
          type: 'in',
          categoryId: '',
          accountId: 'a1',
        ),
      );
    }
    if (back % 3 == 1) {
      rows.add(
        Entry(
          id: 'in${n++}',
          date: dateAtPeriodDay(key, 25, 18),
          amount: 3500,
          type: 'in',
          categoryId: '',
          accountId: 'a1',
          merchant: 'Freelance',
        ),
      );
    }
    // Two to three spending days a week across the 30-day period.
    for (int d = 1; d <= 30; d++) {
      if (next(10) < 6) continue;
      final String cat = cats[next(cats.length)];
      final double base = switch (cat) {
        'groceries' => 420,
        'food' => 180,
        'transport' => 90,
        'bills' => 700,
        'shopping' => 650,
        _ => 300,
      };
      rows.add(
        Entry(
          id: 'r${n++}',
          date: dateAtPeriodDay(key, 25, d),
          amount: (base * (0.45 + next(150) / 100) * 100).roundToDouble() / 100,
          type: 'out',
          categoryId: cat,
          accountId: next(4) == 0 ? 'a2' : 'a1',
          merchant: switch (cat) {
            'groceries' => 'Carrefour',
            'food' => 'Koshary Abou Tarek',
            'transport' => 'Uber',
            'bills' => 'Vodafone',
            'shopping' => 'Amazon',
            _ => 'Seif Pharmacy',
          },
        ),
      );
    }
    // The rent, once, on the first day of the period.
    rows.add(
      Entry(
        id: 'r${n++}',
        date: dateAtPeriodDay(key, 25, 1),
        amount: 5000,
        type: 'out',
        categoryId: 'bills',
        accountId: 'a1',
        merchant: 'Rent',
      ),
    );
  }

  return MoneyData(
    settings: Settings(monthStart: 25),
    month: '2026-11',
    accounts: <Account>[
      Account(id: 'a1', name: 'Example Bank', currency: 'EGP'),
      Account(id: 'a2', name: 'Cash', currency: 'EGP'),
    ],
    categories: <Category>[
      Category(id: 'food', en: 'Food', ar: 'الأكل'),
      Category(id: 'groceries', en: 'Groceries', ar: 'بقالة', group: 'food'),
      Category(id: 'transport', en: 'Transport', ar: 'مواصلات'),
      Category(id: 'bills', en: 'Bills', ar: 'فواتير'),
      Category(id: 'shopping', en: 'Shopping', ar: 'تسوق'),
      Category(id: 'health', en: 'Health', ar: 'صحة'),
    ],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[],
    entries: rows,
  );
}

Future<void> _pump(
  WidgetTester tester,
  MoneyData data,
  String lang, {
  bool light = false,
}) async {
  final Palette p = light ? Palette.light : Palette.dark;
  tester.view.physicalSize = const Size(364, 1500);
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(bottom: 34);
  tester.view.viewPadding = const FakeViewPadding(bottom: 34);
  addTearDown(tester.view.reset);

  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore store = MoneyStore();
  await store.load();
  store.uiLang = lang;
  store.data = data;
  final MoneyStrings t = MoneyStrings(lang);

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: MoneyScope(
        palette: p,
        strings: t,
        rtl: t.ar,
        store: store,
        child: AnimatedBuilder(
          animation: store,
          builder: (BuildContext c, Widget? _) => Scaffold(
            backgroundColor: p.canvas,
            body: AnalysisScreen(store: store),
          ),
        ),
      ),
    ),
  );
  await tester.runAsync(() async {
    await precacheImage(
      const AssetImage('assets/brand/app_icon.png'),
      tester.element(find.byType(AnalysisScreen)),
    );
  });
  // The chart draws itself over 520ms. One long pump starts that animation
  // without running it, which captures a frame with the line clipped away and
  // reads as an empty chart; pump, then let it run to the end.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _tapTab(WidgetTester tester, String label) async {
  await tester.tap(find.text(label).last);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _tapRange(WidgetTester tester, String label) async {
  await tester.tap(find.text(label).last);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_fonts);

  testWidgets('a real year: expenses one month, both languages', (
    WidgetTester tester,
  ) async {
    if (Platform.environment['ANALYSIS_CAPTURE'] != '1') return;
    await _pump(tester, _year(), 'en');
    await expectLater(
      find.byType(AnalysisScreen),
      matchesGoldenFile('goldens/shape_exp_1m_en.png'),
    );

    await _pump(tester, _year(), 'ar');
    await expectLater(
      find.byType(AnalysisScreen),
      matchesGoldenFile('goldens/shape_exp_1m_ar.png'),
    );
  });

  testWidgets('a real year: income one month', (WidgetTester tester) async {
    if (Platform.environment['ANALYSIS_CAPTURE'] != '1') return;
    await _pump(tester, _year(), 'en');
    await _tapTab(tester, 'Income');
    await expectLater(
      find.byType(AnalysisScreen),
      matchesGoldenFile('goldens/shape_inc_1m_en.png'),
    );
  });

  testWidgets('a real year: twelve months, both languages', (
    WidgetTester tester,
  ) async {
    if (Platform.environment['ANALYSIS_CAPTURE'] != '1') return;
    await _pump(tester, _year(), 'en');
    await _tapRange(tester, '12 months');
    await expectLater(
      find.byType(AnalysisScreen),
      matchesGoldenFile('goldens/shape_exp_12m_en.png'),
    );

    await _pump(tester, _year(), 'ar');
    await _tapRange(tester, '١٢ شهور');
    await expectLater(
      find.byType(AnalysisScreen),
      matchesGoldenFile('goldens/shape_exp_12m_ar.png'),
    );
  });

  testWidgets('a real year: three months and the light theme', (
    WidgetTester tester,
  ) async {
    if (Platform.environment['ANALYSIS_CAPTURE'] != '1') return;
    await _pump(tester, _year(), 'en');
    await _tapRange(tester, '3 months');
    await expectLater(
      find.byType(AnalysisScreen),
      matchesGoldenFile('goldens/shape_exp_3m_en.png'),
    );

    await _pump(tester, _year(), 'en', light: true);
    await expectLater(
      find.byType(AnalysisScreen),
      matchesGoldenFile('goldens/shape_exp_1m_light_en.png'),
    );
  });
}
