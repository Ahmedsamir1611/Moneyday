/// The chart under his finger.
///
/// Dragging inside the plot moves the marker to the nearest bucket and the
/// bubble says that bucket's own name and amount, at both ends of the axis and
/// in the middle; a day with nothing on it answers its date and zero. Releasing
/// leaves the selection a moment, then the chart goes back to its own
/// highlighted point. A horizontal drag scrubs and does not scroll the page; a
/// vertical drag still scrolls it.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/design/trend_chart.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/data/period.dart';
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

/// One period, 25 Nov to 24 Dec, with money on three days only: the first, the
/// fifth and the last. Every other day is quiet, which is what the scrub has to
/// answer for.
MoneyData _period() {
  Entry row(String id, int day, double amount, String cat, String merchant) =>
      Entry(
        id: id,
        date: dateAtPeriodDay('2026-11', 25, day),
        amount: amount,
        type: 'out',
        categoryId: cat,
        accountId: 'a1',
        merchant: merchant,
      );
  return MoneyData(
    settings: Settings(monthStart: 25),
    month: '2026-11',
    accounts: <Account>[Account(id: 'a1', name: 'CIB', currency: 'EGP')],
    categories: <Category>[
      Category(id: 'bills', en: 'Bills', ar: 'فواتير'),
      Category(id: 'groceries', en: 'Groceries', ar: 'بقالة'),
      Category(id: 'food', en: 'Food', ar: 'الأكل'),
    ],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[],
    entries: <Entry>[
      row('r1', 1, 1000, 'bills', 'Rent'),
      row('r2', 5, 250.50, 'groceries', 'Carrefour'),
      row('r3', 30, 10.25, 'food', 'Koshary'),
    ],
  );
}

/// A year: a salary at the start of each period and spending on a handful of
/// days, so twelve month-buckets all have something in them.
MoneyData _year() {
  final List<Entry> rows = <Entry>[];
  int n = 0;
  for (int back = 11; back >= 0; back--) {
    final String key = shiftPeriodKey('2026-11', -back);
    rows.add(Entry(id: 'i${n++}', date: dateAtPeriodDay(key, 25, 1), amount: 18000, type: 'in', categoryId: '', accountId: 'a1', merchant: 'Salary'));
    for (final int d in <int>[2, 6, 9, 14, 19, 23, 27]) {
      rows.add(Entry(id: 'e${n++}', date: dateAtPeriodDay(key, 25, d), amount: 200.0 + (d * 37) + back * 11, type: 'out', categoryId: 'groceries', accountId: 'a1', merchant: 'Carrefour'));
    }
    rows.add(Entry(id: 'r${n++}', date: dateAtPeriodDay(key, 25, 1), amount: 5000, type: 'out', categoryId: 'bills', accountId: 'a1', merchant: 'Rent'));
  }
  final MoneyData base = _period();
  return MoneyData(
    settings: base.settings,
    month: base.month,
    accounts: base.accounts,
    categories: base.categories,
    budgets: base.budgets,
    goals: base.goals,
    bills: base.bills,
    entries: rows,
  );
}

Future<void> _pump(WidgetTester tester, String lang, {MoneyData? data}) async {
  final Palette p = Palette.dark;
  tester.view.physicalSize = const Size(364, 1400);
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(bottom: 34);
  tester.view.viewPadding = const FakeViewPadding(bottom: 34);
  addTearDown(tester.view.reset);

  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore store = MoneyStore();
  await store.load();
  store.uiLang = lang;
  store.data = data ?? _period();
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
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

/// Where the middle of bucket [i] is, in the plot's own coordinates. The painter
/// leaves 34 px at the trailing edge for the scale.
Offset _bucket(WidgetTester tester, int i, int n) {
  final Rect r = tester.getRect(find.byType(TrendChart));
  final double plot = r.width - 34;
  final double x = n <= 1 ? plot / 2 : (i / (n - 1)) * plot;
  return Offset(r.left + x, r.top + r.height / 2);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_fonts);

  testWidgets('renders: the finger on a bucket, one month and twelve', (
    WidgetTester tester,
  ) async {
    if (Platform.environment['ANALYSIS_CAPTURE'] != '1') return;
    final SemanticsHandle h = tester.ensureSemantics();
    for (final String lang in <String>['en', 'ar']) {
      await _pump(tester, lang);
      final TestGesture g = await tester.startGesture(_bucket(tester, 0, 30));
      await tester.pump();
      await g.moveTo(_bucket(tester, 4, 30));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await expectLater(
        find.byType(AnalysisScreen),
        matchesGoldenFile('goldens/scrub_1m_$lang.png'),
      );
      await g.up();
      await tester.pump();
    }
    h.dispose();
  });

  testWidgets('renders: twelve months with a month held', (
    WidgetTester tester,
  ) async {
    if (Platform.environment['ANALYSIS_CAPTURE'] != '1') return;
    final SemanticsHandle h = tester.ensureSemantics();
    await _pump(tester, 'en', data: _year());
    await tester.tap(find.text('12 months').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    final TestGesture g = await tester.startGesture(_bucket(tester, 0, 12));
    await tester.pump();
    await g.moveTo(_bucket(tester, 8, 12));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await expectLater(
      find.byType(AnalysisScreen),
      matchesGoldenFile('goldens/scrub_12m_en.png'),
    );
    await g.up();
    await tester.pump();
    h.dispose();
  });
}
