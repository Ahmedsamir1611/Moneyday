/// Three directions for the Analysis screen, drawn on the same busy month so
/// they can be compared honestly.
///
/// These are renders for a choice, not the shipped screen: the real Analysis
/// page keeps its own layout until one of these is picked. Everything they draw
/// is the app's own: the same LineChart, the same palette, the same strings,
/// the same series and the same totals.
///   DIRECTIONS_CAPTURE=1 flutter test test/analysis_directions_test.dart --update-goldens
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/format.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/period.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/components.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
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

/// A month that looks like a month: small spending most days, a few bigger
/// shops, one spike.
List<Entry> _busyRows() {
  const List<double> shape = <double>[
    35, 0, 62, 18, 0, 140, 22, 48, 0, 30, 12, 88, 0, 0, 55, 26, 34, 0, 71, 19,
    240, 0, 44, 16, 0, 58, 27, 33, 0, 1500,
  ];
  final List<Entry> rows = <Entry>[];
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
  rows.add(
    Entry(
      id: 'in1',
      date: '2026-12-25',
      amount: 24000,
      type: 'in',
      accountId: 'a1',
      categoryId: 'income',
    ),
  );
  return rows;
}

class _Totals {
  _Totals(this.spent, this.income, this.points, this.days, this.average);
  final double spent;
  final double income;
  final List<ChartPoint> points;
  final int days;
  final double average;
}

_Totals _totals() {
  final List<Entry> rows = _busyRows();
  final int days = periodLength('2026-12', 25);
  final List<ChartPoint> points = <ChartPoint>[];
  double spent = 0;
  for (int i = 1; i <= days; i++) {
    final String date = dateAtPeriodDay('2026-12', 25, i);
    double v = 0;
    for (final Entry e in rows) {
      if (e.date == date && e.type == 'out') v += e.amount;
    }
    spent += v;
    points.add(
      ChartPoint(
        a: 0,
        b: v,
        at: days <= 1 ? 0 : (i - 1) / (days - 1),
        tick: i == 1
            ? '1 Dec'
            : (i == 8 ? '8 Dec' : (i == 15 ? '15 Dec' : (i == 22 ? '22 Dec' : ''))),
      ),
    );
  }
  double income = 0;
  for (final Entry e in rows) {
    if (e.type == 'in') income += e.amount;
  }
  return _Totals(spent, income, points, days, spent / days);
}

Widget _shell({
  required String label,
  required String direction,
  required MoneyStrings t,
  required Palette p,
  required Widget body,
}) {
  return Directionality(
    textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
    child: Scaffold(
      backgroundColor: p.canvas,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: Row(
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: p.accentWash,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      direction,
                      style: MoneyText.base(
                        p,
                        size: 11,
                        w: FontWeight.w800,
                        color: p.accentText,
                        height: 1.1,
                        tracking: 0,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(label, style: MoneyText.label(p)),
                ],
              ),
            ),
            Expanded(child: body),
          ],
        ),
      ),
    ),
  );
}

/// A: the period's spend is the hero, the chart is its evidence, the rest is a
/// compact row underneath.
Widget _directionA(Palette p, MoneyStrings t, _Totals d) {
  return ListView(
    padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
    children: <Widget>[
      Text(t.spent.toUpperCase(), style: MoneyText.label(p)),
      const SizedBox(height: 4),
      Text(
        '${formatMoney(d.spent)} ${t.currency}',
        maxLines: 1,
        style: MoneyText.base(
          p,
          size: 24,
          w: FontWeight.w800,
          height: 1.1,
          tracking: 0,
        ),
      ),
      const SizedBox(height: 6),
      Text(
        '${t.daily} ${formatMoney(d.average)} ${t.currency}',
        style: MoneyText.base(p, size: 12, color: p.ink3, height: 1.3, tracking: 0),
      ),
      const SizedBox(height: 14),
      LineChart(
        points: d.points,
        color: kAccent,
        height: 170,
        scaleLabel: formatMoney(d.spent * 0.3),
      ),
      const SizedBox(height: 22),
      Container(height: 1, color: p.ring),
      const SizedBox(height: 12),
      Row(
        children: <Widget>[
          _mini(p, t.income, formatMoney(d.income), p.pos),
          const SizedBox(width: 24),
          _mini(p, t.anNet, formatMoney(d.income - d.spent), null),
          const SizedBox(width: 24),
          _mini(
            p,
            t.anSavings,
            '${(((d.income - d.spent) / d.income) * 100).round()}%',
            null,
          ),
        ],
      ),
    ],
  );
}

Widget _mini(Palette p, String label, String value, Color? color) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Text(label.toUpperCase(), style: MoneyText.label(p)),
      const SizedBox(height: 3),
      Text(
        value,
        style: MoneyText.base(
          p,
          size: 15,
          w: FontWeight.w700,
          color: color,
          height: 1.15,
          tracking: 0,
        ),
      ),
    ],
  );
}

Widget _card(Palette p, Widget child, {EdgeInsets? pad}) => Container(
  padding: pad ?? const EdgeInsets.all(14),
  decoration: BoxDecoration(
    color: p.surface,
    borderRadius: BorderRadius.circular(18),
    border: Border.all(color: p.ring),
  ),
  child: child,
);

/// B: a card per idea, the chart in its own card with the axis inside it, and a
/// 2x2 of figures whose first cell leads.
Widget _directionB(Palette p, MoneyStrings t, _Totals d) {
  Widget cell(String label, String value, {bool lead = false}) => Padding(
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label.toUpperCase(), style: MoneyText.label(p)),
        const SizedBox(height: 4),
        Text(
          value,
          style: MoneyText.base(
            p,
            size: lead ? 26 : 17,
            w: lead ? FontWeight.w800 : FontWeight.w700,
            height: 1.1,
            tracking: 0,
          ),
        ),
      ],
    ),
  );

  return ListView(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
    children: <Widget>[
      _card(
        p,
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(t.spent.toUpperCase(), style: MoneyText.label(p)),
            const SizedBox(height: 4),
            Text(
              '${formatMoney(d.spent)} ${t.currency}',
              style: MoneyText.base(
                p,
                size: 24,
                w: FontWeight.w800,
                height: 1.1,
                tracking: 0,
              ),
            ),
            const SizedBox(height: 10),
            LineChart(
              points: d.points,
              color: kAccent,
              height: 150,
              scaleLabel: formatMoney(d.spent * 0.3),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: _card(
              p,
              cell(t.income, formatMoney(d.income), lead: true),
              pad: EdgeInsets.zero,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _card(
              p,
              cell(t.anNet, formatMoney(d.income - d.spent)),
              pad: EdgeInsets.zero,
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: _card(
              p,
              cell(
                t.anSavings,
                '${(((d.income - d.spent) / d.income) * 100).round()}%',
              ),
              pad: EdgeInsets.zero,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _card(
              p,
              cell(t.daily, formatMoney(d.average)),
              pad: EdgeInsets.zero,
            ),
          ),
        ],
      ),
    ],
  );
}

/// C: no boxes. One number, then the shape of the month full width, then the
/// other figures as a list with hairlines, each line one idea.
Widget _directionC(Palette p, MoneyStrings t, _Totals d) {
  Widget line(String label, String value, {Color? color}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 11),
    child: Row(
      children: <Widget>[
        Text(
          label,
          style: MoneyText.base(
            p,
            size: 13,
            w: FontWeight.w600,
            color: p.ink2,
            height: 1.2,
            tracking: 0,
          ),
        ),
        const Spacer(),
        Text(
          value,
          style: MoneyText.base(
            p,
            size: 15,
            w: FontWeight.w700,
            color: color,
            height: 1.2,
            tracking: 0,
          ),
        ),
      ],
    ),
  );

  return ListView(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
    children: <Widget>[
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Text(
            formatMoney(d.spent),
            style: MoneyText.base(
              p,
              size: 34,
              w: FontWeight.w800,
              height: 1,
              tracking: 0,
            ),
          ),
          const SizedBox(width: 6),
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              '${t.currency} · ${t.spent}',
              style: MoneyText.base(
                p,
                size: 12,
                w: FontWeight.w600,
                color: p.ink3,
                height: 1.1,
                tracking: 0,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 18),
      // Full width, no card: the line is the page's own drawing.
      Transform.translate(
        offset: const Offset(-20, 0),
        child: SizedBox(
          width: 404,
          child: LineChart(
            points: d.points,
            color: kAccent,
            height: 160,
            scaleLabel: formatMoney(d.spent * 0.3),
          ),
        ),
      ),
      const SizedBox(height: 8),
      Text(
        '${t.daily} ${formatMoney(d.average)} ${t.currency} · ${d.days} days',
        style: MoneyText.base(
          p,
          size: 12,
          w: FontWeight.w500,
          color: p.ink3,
          height: 1.3,
          tracking: 0,
        ),
      ),
      const SizedBox(height: 10),
      Container(height: 1, color: p.ring),
      line(t.income, formatMoney(d.income), color: p.pos),
      Container(height: 1, color: p.ring),
      line(t.anNet, formatMoney(d.income - d.spent)),
      Container(height: 1, color: p.ring),
      line(
        t.anSavings,
        '${(((d.income - d.spent) / d.income) * 100).round()}%',
      ),
      Container(height: 1, color: p.ring),
    ],
  );
}

Future<void> _pump(WidgetTester tester, String lang, int which) async {
  tester.view.physicalSize = const Size(364, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore store = MoneyStore();
  await store.load();
  store.uiLang = lang;
  final MoneyStrings t = MoneyStrings(lang);
  const Palette p = Palette.dark;
  final _Totals d = _totals();
  final String label = lang == 'ar' ? 'تحليل · ديسمبر' : 'Analysis · December';
  final Widget body = which == 0
      ? _directionA(p, t, d)
      : (which == 1 ? _directionB(p, t, d) : _directionC(p, t, d));
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: MoneyScope(
        palette: p,
        strings: t,
        rtl: t.ar,
        store: store,
        child: _shell(
          label: label,
          direction: <String>['A', 'B', 'C'][which],
          t: t,
          p: p,
          body: body,
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_fonts);

  for (int i = 0; i < 3; i++) {
    for (final String lang in <String>['en', 'ar']) {
      testWidgets(
        'direction ${<String>['A', 'B', 'C'][i]} $lang',
        skip: Platform.environment['DIRECTIONS_CAPTURE'] != '1',
        (WidgetTester tester) async {
          await _pump(tester, lang, i);
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile(
              'goldens/direction_${<String>['a', 'b', 'c'][i]}_$lang.png',
            ),
          );
        },
      );
    }
  }
}
