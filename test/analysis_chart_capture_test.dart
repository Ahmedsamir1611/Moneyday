/// The line chart on Analysis, drawn with his own numbers.
///
/// He read the axis as days of the calendar month and the single point as a
/// line climbing at the end. This draws the period 25 Nov - 24 Dec, one expense
/// of 100.50 on its first day, and 270 of income later in it - so the picture
/// says whether the axis names dates, whether today carries a mark, and whether
/// income and expenses now look different.
///   ANALYSIS_CAPTURE=1 flutter test test/analysis_chart_capture_test.dart --update-goldens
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

/// His period: 25 Nov - 24 Dec, one expense on its first day, income later.
MoneyData _data({bool empty = false}) => MoneyData(
  settings: Settings(monthStart: 25),
  month: '2026-11',
  accounts: <Account>[Account(id: 'a1', name: 'CIB', currency: 'EGP')],
  categories: <Category>[
    Category(id: 'food', en: 'Food', ar: 'الأكل'),
    Category(id: 'groceries', en: 'Groceries', ar: 'بقالة', group: 'food'),
  ],
  budgets: <String, double>{},
  goals: <Goal>[],
  bills: <Bill>[],
  entries: empty
      ? <Entry>[]
      : <Entry>[
          // Day 1 of the period.
          Entry(
            id: '1',
            date: '2026-11-25',
            amount: 100.50,
            type: 'out',
            categoryId: 'groceries',
            accountId: 'a1',
            month: '2026-11',
          ),
          // Day 11 of the period.
          Entry(
            id: '2',
            date: '2026-12-05',
            amount: 270,
            type: 'in',
            categoryId: '',
            accountId: 'a1',
            month: '2026-11',
          ),
        ],
);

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
            // The app paints its own background behind every page; a bare
            // Scaffold here would put the dark text on white.
            backgroundColor: p.canvas,
            body: AnalysisScreen(store: store),
          ),
        ),
      ),
    ),
  );
  // The brand mark is an image: a golden taken before it decodes shows an empty
  // tile, which reads as a missing asset on a screen that has one.
  await tester.runAsync(() async {
    await precacheImage(
      const AssetImage('assets/brand/app_icon.png'),
      tester.element(find.byType(AnalysisScreen)),
    );
  });
  await tester.pump(const Duration(milliseconds: 400));
  // The chart draws its peak bubble when it has finished arriving; a capture
  // taken mid-animation would show a chart with no marker and read as a bug.
  await tester.pump(const Duration(milliseconds: 700));
}

/// A month that looks like a month: small spending most days, a bigger shop
/// now and then, one spike. The one-spike fixture says nothing about whether
/// the fill swallows the line on real data.
MoneyData _busy() {
  final List<Entry> rows = <Entry>[];
  final List<double> shape = <double>[
    35, 0, 62, 18, 0, 140, 22, 48, 0, 30, 12, 88, 0, 0, 55, 26, 34, 0, 71, 19,
    240, 0, 44, 16, 0, 58, 27, 33, 0, 1500,
  ];
  for (int i = 0; i < shape.length; i++) {
    if (shape[i] <= 0) continue;
    rows.add(
      Entry(
        id: 'b$i',
        date: dateAtPeriodDay('2026-12', 25, i + 1),
        amount: shape[i],
        type: 'out',
        accountId: 'a1',
        categoryId: 'food',
        merchant: 'Shop $i',
      ),
    );
  }
  return MoneyData(
    settings: Settings(lang: 'en'),
    accounts: <Account>[Account(id: 'a1', name: 'Cash', opening: 0)],
    categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[],
    entries: rows,
  );
}

/// His real shape: a month where money moved on five days, not thirty. The
/// bars are only those five days, so they can be compared side by side.
MoneyData _few() {
  const List<List<Object>> rows = <List<Object>>[
    <Object>[3, 240.0, 'out', 'groceries', 'Metro'],
    <Object>[9, 65.5, 'out', 'food', 'Koshary'],
    <Object>[14, 130.0, 'out', 'food', 'Delivery'],
    <Object>[21, 18.0, 'out', 'groceries', 'Bakery'],
    <Object>[27, 412.0, 'out', 'groceries', 'Carrefour'],
    <Object>[6, 900.0, 'in', '', ''],
    <Object>[24, 300.0, 'in', '', ''],
    // The month before: what the "+x% vs last month" line compares against.
    <Object>[-32, 300.0, 'out', 'groceries', 'Metro'],
    <Object>[-26, 200.0, 'out', 'food', 'Koshary'],
    <Object>[-27, 640.0, 'in', '', ''],
  ];
  return MoneyData(
    settings: Settings(monthStart: 25),
    month: '2026-11',
    accounts: <Account>[Account(id: 'a1', name: 'CIB', currency: 'EGP')],
    categories: <Category>[
      Category(id: 'food', en: 'Food', ar: 'الأكل'),
      Category(id: 'groceries', en: 'Groceries', ar: 'بقالة', group: 'food'),
    ],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[],
    entries: <Entry>[
      for (int i = 0; i < rows.length; i++)
        Entry(
          id: 'f$i',
          date: (rows[i][0] as int) > 0
              ? dateAtPeriodDay('2026-11', 25, rows[i][0] as int)
              : dateAtPeriodDay(
                  '2026-10',
                  25,
                  -(rows[i][0] as int),
                ),
          amount: rows[i][1] as double,
          type: rows[i][2] as String,
          categoryId: rows[i][3] as String,
          accountId: 'a1',
          merchant: rows[i][4] as String,
        ),
    ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(_fonts);

  testWidgets(
    'a month with five spending days',
    skip: Platform.environment['ANALYSIS_CAPTURE'] != '1',
    (WidgetTester tester) async {
      for (final String lang in <String>['en', 'ar']) {
        await _pump(tester, _few(), lang);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/analysis_few_$lang.png'),
        );
      }
    },
  );

  testWidgets(
    'the analysis chart, a busy month',
    skip: Platform.environment['ANALYSIS_CAPTURE'] != '1',
    (WidgetTester tester) async {
      await _pump(tester, _busy(), 'en');
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/analysis_busy_en.png'),
      );
    },
  );

  for (final bool light in <bool>[false, true]) {
    final String mode = light ? 'light' : 'dark';
    testWidgets(
      'the analysis chart, one month, $mode',
      skip: Platform.environment['ANALYSIS_CAPTURE'] != '1',
      (WidgetTester tester) async {
        await _pump(tester, _data(), 'en', light: light);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/analysis_1m_${mode}_en.png'),
        );
        await tester.tap(find.text('12 months').first);
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/analysis_12m_${mode}_en.png'),
        );
      },
    );
  }

  for (final String lang in <String>['en', 'ar']) {
    final MoneyStrings t = MoneyStrings(lang);

    testWidgets(
      'the analysis chart, expenses, $lang',
      skip: Platform.environment['ANALYSIS_CAPTURE'] != '1',
      (WidgetTester tester) async {
        await _pump(tester, _data(), lang);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/analysis_exp_$lang.png'),
        );

        // The same period in income: the shape has to differ, because the shape
        // is now the month.
        await tester.tap(find.text(t.incomes).first);
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/analysis_inc_$lang.png'),
        );
      },
    );

    testWidgets(
      'the analysis chart, twelve months, $lang',
      skip: Platform.environment['ANALYSIS_CAPTURE'] != '1',
      (WidgetTester tester) async {
        await _pump(tester, _data(), lang);
        for (final int n in <int>[3, 6, 12]) {
          await tester.tap(find.text(t.rangeLabel(n)).first);
          await tester.pumpAndSettle();
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('goldens/analysis_${n}m_$lang.png'),
          );
        }
      },
    );
  }

  testWidgets(
    'income at twelve months, and the light theme in Arabic',
    skip: Platform.environment['ANALYSIS_CAPTURE'] != '1',
    (WidgetTester tester) async {
      // Income over a year: the tile under the hero becomes the spending, and
      // the sections have to read "where the money came from".
      await _pump(tester, _few(), 'en');
      await tester.tap(find.text(MoneyStrings('en').incomes).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(MoneyStrings('en').rangeLabel(12)).first);
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/analysis_inc12_en.png'),
      );
      // The light theme, in Arabic: the chart's scale, its dates and the bubble
      // on the peak were built on the dark canvas.
      await _pump(tester, _few(), 'ar', light: true);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/analysis_light_ar.png'),
      );
    },
  );

  testWidgets(
    'the analysis chart, an empty period',
    skip: Platform.environment['ANALYSIS_CAPTURE'] != '1',
    (WidgetTester tester) async {
      await _pump(tester, _data(empty: true), 'en');
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/analysis_empty_en.png'),
      );
    },
  );
}
