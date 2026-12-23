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
import 'package:moneyday/data/period.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/design/trend_chart.dart';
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

Future<void> _pump(WidgetTester tester, String lang) async {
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
  store.data = _period();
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

/// The bubble's own words, read off the chart's semantics label.
String _bubble(WidgetTester tester) {
  final Finder f = find.descendant(
    of: find.byType(TrendChart),
    matching: find.byType(Semantics),
  );
  for (final Element e in f.evaluate()) {
    final SemanticsNode? node = e.renderObject?.debugSemantics;
    final String label = node?.label ?? '';
    if (label.isNotEmpty) return label;
  }
  return '';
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

  testWidgets('a finger at either end and in the middle lands on that bucket '
      'and the bubble says its date and its amount', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await _pump(tester, 'en');

    // The first day of the period: the rent.
    TestGesture g = await tester.startGesture(_bucket(tester, 0, 30));
    await tester.pump();
    expect(_bubble(tester), contains('25 Nov'));
    expect(_bubble(tester), contains('1,000'));

    // The last day: the small one.
    await g.moveTo(_bucket(tester, 29, 30));
    await tester.pump();
    expect(_bubble(tester), contains('24 Dec'));
    expect(_bubble(tester), contains('10.25'));

    // The fifth day, in between: the shop.
    await g.moveTo(_bucket(tester, 4, 30));
    await tester.pump();
    expect(_bubble(tester), contains('29 Nov'));
    expect(_bubble(tester), contains('250.50'));

    // A quiet day answers too: its date, and zero.
    await g.moveTo(_bucket(tester, 14, 30));
    await tester.pump();
    expect(_bubble(tester), contains('9 Dec'));
    expect(_bubble(tester), contains('0'));

    await g.up();
    await tester.pump();
    // It stays where he left it for a moment, then goes back to the peak.
    expect(_bubble(tester), contains('9 Dec'));
    await tester.pump(const Duration(milliseconds: 1600));
    expect(_bubble(tester), contains('25 Nov'));
    expect(_bubble(tester), contains('1,000'));
    handle.dispose();
  });

  testWidgets('a horizontal drag scrubs and does not scroll the page, and a '
      'vertical drag still scrolls it', (WidgetTester tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await _pump(tester, 'en');

    final ScrollableState scroll = tester.state<ScrollableState>(
      find.byType(Scrollable).first,
    );
    final double before = scroll.position.pixels;

    final TestGesture h = await tester.startGesture(_bucket(tester, 0, 30));
    await tester.pump();
    await h.moveTo(_bucket(tester, 20, 30));
    await tester.pump();
    await h.up();
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      scroll.position.pixels,
      before,
      reason: 'a finger inside the chart scrolled the page sideways',
    );

    final Offset mid = _bucket(tester, 15, 30);
    await tester.dragFrom(mid, const Offset(0, -180));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      scroll.position.pixels,
      greaterThan(before),
      reason: 'a vertical drag inside the chart no longer scrolls the page',
    );
    handle.dispose();
  });

  testWidgets('Arabic follows the same physical finger position', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await _pump(tester, 'ar');

    final TestGesture g = await tester.startGesture(_bucket(tester, 0, 30));
    await tester.pump();
    // The first day is the rent here too: the axis runs the same way in both
    // languages, only the words on it change.
    // Arabic writes the figure in its own digits; the separators stay Latin.
    expect(_bubble(tester), contains('١,٠٠٠'));
    await g.moveTo(_bucket(tester, 29, 30));
    await tester.pump();
    expect(_bubble(tester), contains('١٠.٢٥'));
    await g.up();
    await tester.pump(const Duration(milliseconds: 1600));
    handle.dispose();
  });
}
