import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/format.dart';
import '../data/models.dart';
import '../data/period.dart';
import '../data/store.dart';
import '../design/account_state.dart';
import '../design/components.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';
import 'web_frame.dart';

/// Analysis on a window: the chart takes the wide half, the figures sit beside
/// it, and the categories run underneath at their own width - the shape a
/// screen gets when it has a desk to fill instead of a pocket.
class WebAnalysis extends StatefulWidget {
  const WebAnalysis({super.key, required this.store});

  final MoneyStore store;

  @override
  State<WebAnalysis> createState() => _WebAnalysisState();
}

class _WebAnalysisState extends State<WebAnalysis> {
  static const List<int> _ranges = <int>[1, 3, 6, 12];
  int _range = 1;
  bool _incomeMode = false;

  String get _type => _incomeMode ? 'in' : 'out';

  List<String> _monthsBack(String current, int n) {
    final List<String> parts = current.split('-');
    int y = int.tryParse(parts.first) ?? DateTime.now().year;
    int m = parts.length > 1
        ? (int.tryParse(parts[1]) ?? DateTime.now().month)
        : DateTime.now().month;
    final List<String> out = <String>[];
    for (int i = n - 1; i >= 0; i--) {
      int mm = m - i;
      int yy = y;
      while (mm <= 0) {
        mm += 12;
        yy -= 1;
      }
      out.add('$yy-${mm.toString().padLeft(2, '0')}');
    }
    return out;
  }

  bool _counts(MoneyData d, Entry e) =>
      d.currencyOfAccount(e.accountId) == d.moneyCurrency;

  double _totalIn(MoneyData d, String month, String type) {
    double v = 0;
    for (final Entry e in d.entries) {
      if (d.inPeriod(month, e) && e.type == type && _counts(d, e)) v += e.amount;
    }
    return v;
  }

  double _totalOn(MoneyData d, String month, int day, String type) {
    final String key = dateAtPeriodDay(month, d.monthStart, day);
    double v = 0;
    for (final Entry e in d.entries) {
      if (e.date == key && e.type == type && _counts(d, e)) v += e.amount;
    }
    return v;
  }

  String _dayTick(int day, int last, String month, int startDay, bool ar) {
    final bool weekly = (day - 1) % 7 == 0;
    final bool finalDay = day == last;
    final bool crowded = last - day < 3 && last - day > 0;
    if (!finalDay && (!weekly || crowded)) return '';
    return shortDate(dateAtPeriodDay(month, startDay, day), ar: ar);
  }

  String _monthTick(int i, int n, String month, bool ar) {
    final int every = n <= 3 ? 1 : (n <= 6 ? 2 : 3);
    if ((n - 1 - i) % every != 0) return '';
    final int m = int.tryParse(month.split('-').last) ?? 1;
    final String name = (ar ? kMonthNamesAr : kMonthNames)[(m - 1).clamp(0, 11)];
    return ar ? name : name.substring(0, 3);
  }

  @override
  Widget build(BuildContext context) {
    final MoneyData d = widget.store.data;
    final Palette p = MoneyScope.of(context).palette;
    final MoneyStrings t = MoneyScope.of(context).strings;
    final bool ar = t.ar;
    final bool pending = accountPending(widget.store);

    final List<String> months = _monthsBack(d.month, _range);
    final double income = months.fold<double>(
      0,
      (double a, String m) => a + _totalIn(d, m, 'in'),
    );
    final double spent = months.fold<double>(
      0,
      (double a, String m) => a + _totalIn(d, m, 'out'),
    );
    final double net = income - spent;
    final int? rate = income > 0 ? (net / income * 100).round() : null;
    final double modeTotal = _incomeMode ? income : spent;
    final bool empty = modeTotal <= 0;

    final List<ChartPoint> points;
    double? todayAt;
    if (_range == 1) {
      final String m = months.last;
      final int days = periodLength(m, d.monthStart);
      final int reached = d.month == m ? d.daysElapsed : days;
      points = <ChartPoint>[
        for (int i = 1; i <= reached; i++)
          ChartPoint(
            a: 0,
            b: _totalOn(d, m, i, _type),
            at: days <= 1 ? 0 : (i - 1) / (days - 1),
            tick: _dayTick(i, reached, m, d.monthStart, ar),
          ),
      ];
      if (d.month == m && reached > 0 && days > 1) {
        todayAt = (reached - 1) / (days - 1);
      }
    } else {
      points = <ChartPoint>[
        for (int i = 0; i < months.length; i++)
          ChartPoint(
            a: 0,
            b: _totalIn(d, months[i], _type),
            tick: _monthTick(i, months.length, months[i], ar),
          ),
      ];
    }

    double top = 0;
    for (final ChartPoint pt in points) {
      top = math.max(top, math.max(pt.a, pt.b));
    }

    // The categories, rolled up to their main heading and folded into one
    // "other" row after the fifth, exactly as the phone folds them.
    final Map<String, double> byCat = <String, double>{};
    for (final Entry e in d.entries) {
      if (d.isInternalTransfer(e)) continue;
      if (e.type != _type) continue;
      if (!months.any((String m) => d.inPeriod(m, e))) continue;
      if (!_counts(d, e)) continue;
      final Category? main = d.mainOf(d.categoryOf(e.categoryId));
      final String id = main?.id ?? '';
      byCat[id] = (byCat[id] ?? 0) + e.amount;
    }
    final List<MapEntry<String, double>> sorted = byCat.entries.toList()
      ..sort(
        (MapEntry<String, double> a, MapEntry<String, double> b) =>
            b.value.compareTo(a.value),
      );
    final List<MapEntry<String, double>> catRows = <MapEntry<String, double>>[];
    final List<String> catIds = <String>[];
    double tail = 0;
    for (int i = 0; i < sorted.length; i++) {
      if (i < 5) {
        catRows.add(sorted[i]);
        catIds.add(sorted[i].key);
      } else {
        tail += sorted[i].value;
      }
    }
    if (tail > 0) {
      catRows.add(MapEntry<String, double>('', tail));
    }
    final Map<String, Color> catColors = categoryColors(catIds);

    final Widget chart = WebCard(
      title: _incomeMode ? t.incomes : t.expenses,
      child: empty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Center(child: WebNote(t.anEmpty)),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(
                      '${formatMoney(modeTotal)} ${currencyLabel(d.moneyCurrency, ar)}',
                      style: MoneyText.base(
                        p,
                        size: 22,
                        w: FontWeight.w600,
                        height: 1.15,
                        tracking: -0.02,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      t.rangeLabel(_range),
                      style: MoneyText.base(
                        p,
                        size: 12,
                        color: p.ink3,
                        height: 1.2,
                        tracking: 0,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                if (_range == 1)
                  LineChart(
                    points: points,
                    color: kAccent,
                    height: 230,
                    scaleLabel: formatMoney(top),
                    todayAt: todayAt,
                  )
                else
                  BarsChart(
                    points: points,
                    colorA: kAccent,
                    colorB: kAccent,
                    height: 230,
                    single: true,
                  ),
              ],
            ),
    );

    final Widget figures = WebCard(
      title: t.analysis,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _Kpi(label: t.income, value: formatMoney(income), color: p.pos, p: p),
          const SizedBox(height: 12),
          _Kpi(label: t.spent, value: formatMoney(spent), color: p.neg, p: p),
          const SizedBox(height: 12),
          _Kpi(
            label: t.anNet,
            value: formatMoney(net),
            color: net < 0 ? p.neg : p.ink,
            p: p,
          ),
          if (rate != null) ...<Widget>[
            const SizedBox(height: 12),
            _Kpi(
              label: t.anSavings,
              value: localizeDigits('$rate%'),
              color: p.ink2,
              p: p,
              sub: t.anOfIncome,
            ),
          ],
        ],
      ),
    );

    final Widget categories = WebCard(
      title: _incomeMode ? t.anByCategoryIncome : t.anByCategory,
      child: catRows.isEmpty
          ? WebNote(t.anEmpty)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                CategoryBar(
                  values: catRows
                      .map((MapEntry<String, double> e) => e.value)
                      .toList(),
                  total: catRows.fold<double>(
                    0,
                    (double a, MapEntry<String, double> e) => a + e.value,
                  ),
                  colors: <Color>[
                    for (final MapEntry<String, double> e in catRows)
                      e.key.isEmpty ? p.ink3 : (catColors[e.key] ?? p.ink3),
                  ],
                ),
                const SizedBox(height: 10),
                for (int i = 0; i < catRows.length; i++)
                  CategoryShareRow(
                    name: catRows[i].key.isEmpty
                        ? t.otherLabel
                        : (d.categoryOf(catRows[i].key)?.name(ar) ?? t.otherLabel),
                    value: catRows[i].value,
                    share: modeTotal <= 0 ? 0 : catRows[i].value / modeTotal,
                    color: catRows[i].key.isEmpty
                        ? p.ink3
                        : (catColors[catRows[i].key] ?? p.ink3),
                    icon: catRows[i].key.isEmpty
                        ? null
                        : categoryIcon(
                            d.categoryOf(catRows[i].key)?.icon.isNotEmpty == true
                                ? d.categoryOf(catRows[i].key)!.icon
                                : catRows[i].key,
                            categoryId: catRows[i].key,
                          ),
                    showTop: i > 0,
                  ),
              ],
            ),
    );

    return WebPage(
      monthLabel: periodLabel(d.month, d.settings.monthStart, ar: ar),
      onPrev: () => widget.store.shiftMonth(-1),
      onNext: () => widget.store.shiftMonth(1),
      title: t.analysis,
      subtitle: '${_incomeMode ? t.incomes : t.expenses} · ${t.rangeLabel(_range)}',
      actions: <Widget>[
        SizedBox(
          width: 210,
          child: SegmentedControl(
            options: <String>[t.expenses, t.incomes],
            index: _incomeMode ? 1 : 0,
            onChanged: (int i) => setState(() => _incomeMode = i == 1),
          ),
        ),
        SizedBox(
          width: 240,
          child: SegmentedControl(
            options: <String>[for (final int n in _ranges) t.rangeLabel(n)],
            index: _ranges.indexOf(_range),
            onChanged: (int i) => setState(() => _range = _ranges[i]),
          ),
        ),
      ],
      children: <Widget>[
        if (pending)
          WebCard(title: t.analysis, child: WebNote(t.loading))
        else ...<Widget>[
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints c) {
              if (c.maxWidth < kWebGridSwitch) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    chart,
                    const SizedBox(height: 16),
                    figures,
                    const SizedBox(height: 16),
                    categories,
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(flex: 3, child: chart),
                      const SizedBox(width: 16),
                      Expanded(flex: 2, child: figures),
                    ],
                  ),
                  const SizedBox(height: 16),
                  categories,
                ],
              );
            },
          ),
        ],
      ],
    );
  }
}

class _Kpi extends StatelessWidget {
  const _Kpi({
    required this.label,
    required this.value,
    required this.color,
    required this.p,
    this.sub,
  });

  final String label;
  final String value;
  final Color color;
  final Palette p;
  final String? sub;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: MoneyText.base(
              p,
              size: 12,
              color: p.ink3,
              height: 1.2,
              tracking: 0,
            ),
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: MoneyText.base(
                p,
                size: 17,
                w: FontWeight.w600,
                color: color,
                height: 1.15,
                tracking: -0.01,
              ),
            ),
            if (sub != null)
              Text(
                sub!,
                style: MoneyText.base(
                  p,
                  size: 10,
                  color: p.ink3,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
