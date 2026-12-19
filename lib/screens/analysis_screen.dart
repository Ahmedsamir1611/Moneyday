import 'package:flutter/material.dart';

import '../data/format.dart';
import '../data/models.dart';
import '../data/period.dart';
import '../data/store.dart';
import '../design/components.dart';
import '../design/chart_options.dart';
import '../design/theme.dart';
import '../design/tokens.dart';

/// Analysis, in the approved B language, split into two readings.
///
/// The switch at the top decides what the screen is about: spending or income.
/// It changes the data behind every section, not just a label. Spending mode
/// answers where the money went, income mode answers where it came from, and
/// each keeps its own chart, categories, accounts, biggest entries, month by
/// month and trends.
class AnalysisScreen extends StatefulWidget {
  const AnalysisScreen({super.key, required this.store});
  final MoneyStore store;

  @override
  State<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends State<AnalysisScreen> {
  static const List<int> _ranges = <int>[1, 3, 6, 12];
  int _range = _initialRange();

  /// false reads spending, true reads income.
  bool _incomeMode = Uri.base.queryParameters['mode'] == 'income';

  /// Review switches: ?range=1|3|6|12 and ?mode=income open the screen there.
  static int _initialRange() {
    final String? r = Uri.base.queryParameters['range'];
    final int? n = r == null ? null : int.tryParse(r);
    return (n == 3 || n == 6 || n == 12) ? n! : 1;
  }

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

  /// Whether this entry's figure can be added to a total in the money's own
  /// currency. It cannot when its account holds another currency: there is no
  /// rate here, so adding 600 dollars to 500 pounds would print a number that
  /// is not in either. Those entries are named in words at the top of the
  /// range instead of being folded in or silently dropped.
  bool _counts(MoneyData d, Entry e) =>
      d.currencyOfAccount(e.accountId) == d.moneyCurrency;

  /// Everything of one type in one month.
  double _totalIn(MoneyData d, String month, String type) {
    double v = 0;
    for (final Entry e in d.entries) {
      if (d.inPeriod(month, e) && e.type == type && _counts(d, e)) v += e.amount;
    }
    return v;
  }

  /// Everything of one type on one day.
  double _totalOn(MoneyData d, String month, int day, String type) {
    final String key = dateAtPeriodDay(month, d.monthStart, day);
    double v = 0;
    for (final Entry e in d.entries) {
      if (e.date == key && e.type == type && _counts(d, e)) v += e.amount;
    }
    return v;
  }

  /// One type in [month] up to [day], so a half-finished month is compared
  /// with the same stretch of the month before it.
  double _totalToDay(
    MoneyData d,
    String month,
    int day,
    String type, {
    String mainId = '',
    String categoryId = '',
  }) {
    double v = 0;
    for (final Entry e in d.entries) {
      if (e.type != type || !d.inPeriod(month, e) || !_counts(d, e)) continue;
      // A main category owns every entry filed under any of its
      // sub-categories, which is what the rows below it are.
      if (mainId.isNotEmpty &&
          d.mainOf(d.categoryOf(e.categoryId))?.id != mainId)
        continue;
      if (categoryId.isNotEmpty && e.categoryId != categoryId) continue;
      final int dd = periodDayOf(e.date, month, d.monthStart);
      if (dd <= day) v += e.amount;
    }
    return v;
  }

  int? _categoryDelta(MoneyData d, String id, int day, {bool asChild = false}) {
    final String prev = _monthsBack(d.month, 2).first;
    final double now = _totalToDay(
      d,
      d.month,
      day,
      _type,
      mainId: asChild ? '' : id,
      categoryId: asChild ? id : '',
    );
    final double before = _totalToDay(
      d,
      prev,
      day,
      _type,
      mainId: asChild ? '' : id,
      categoryId: asChild ? id : '',
    );
    if (before <= 0) return null;
    return ((now - before) / before * 100).round();
  }

  String _tick(String month, bool ar) {
    final int m = int.tryParse(month.split('-').last) ?? 1;
    if (ar) return '$m';
    final String name = kMonthNames[(m - 1).clamp(0, 11)];
    return name.substring(0, 3);
  }

  bool _sameAsCategory(MoneyData d, Entry e) {
    final Category? c = d.categoryOf(e.categoryId);
    if (c == null || e.merchant.isEmpty) return false;
    final String n = e.merchant.trim().toLowerCase();
    return n == c.en.trim().toLowerCase() || n == c.ar.trim().toLowerCase();
  }

  String _dayLabel(String date, bool ar) {
    final List<String> parts = date.split('-');
    if (parts.length < 3) return date;
    final int m = int.tryParse(parts[1]) ?? 1;
    final int day = int.tryParse(parts[2]) ?? 1;
    final String name = (ar
        ? kMonthNamesAr
        : kMonthNames)[(m - 1).clamp(0, 11)];
    return ar ? '$day $name' : '$day ${name.substring(0, 3)}';
  }

  /// Category figures for the current mode, biggest first, with the tail
  /// folded into "other".
  /// The main category he opened, or empty for the top of the tree.
  String _openMain = '';

  List<MapEntry<String, double>> _categoryRows(
    MoneyData d,
    List<String> months,
    bool ar,
    MoneyStrings t,
  ) {
    // Grouped under the main category, the same tree the picker shows, so a
    // screen of five flat rows becomes the shape he actually thinks in.
    final Map<String, double> byCat = <String, double>{};
    for (final Entry e in d.entries) {
      if (e.type != _type || !months.contains(e.month) || !_counts(d, e)) continue;
      final Category? main = d.mainOf(d.categoryOf(e.categoryId));
      if (_openMain.isNotEmpty) {
        // Inside one main category: its own sub-categories are the rows.
        if (main?.id != _openMain) continue;
        byCat[e.categoryId] = (byCat[e.categoryId] ?? 0) + e.amount;
      } else {
        final String key = main?.id ?? e.categoryId;
        byCat[key] = (byCat[key] ?? 0) + e.amount;
      }
    }
    final List<MapEntry<String, double>> sorted = byCat.entries.toList()
      ..sort(
        (MapEntry<String, double> a, MapEntry<String, double> b) =>
            b.value.compareTo(a.value),
      );
    return sorted;
  }

  /// Every money figure on this screen carries its unit. A man whose display
  /// currency is USD and whose account is EGP could not tell whether 150 was
  /// dollars or pounds.
  String _money(String amount) =>
      '$amount ${currencyLabel(widget.store.data.moneyCurrency, MoneyStrings(widget.store.uiLang).ar)}';

  @override
  Widget build(BuildContext context) {
    final MoneyScope scope = MoneyScope.of(context);
    final Palette p = scope.palette;
    final MoneyStrings t = scope.strings;
    final MoneyData d = widget.store.data;
    final bool ar = t.ar;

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
    // The curve wears the colour of the figure it is about: income is green in
    // the stats under it, so a blue income curve would be a second colour for
    // the same idea on one screen.
    final Color seriesColor = _incomeMode ? p.pos : kAccent;

    // One point per day, cumulative, on every range. Three monthly totals
    // drawn as a line is two straight segments with a triangle under them: it
    // is not a curve, and a curve is what he asked for at every range. The
    // same days walked once across the whole range always make one.
    final Map<String, double> perDay = <String, double>{};
    for (final Entry e in d.entries) {
      if (e.type != _type || !_counts(d, e)) continue;
      if (!months.any((String m) => d.inPeriod(m, e))) continue;
      perDay[e.date] = (perDay[e.date] ?? 0) + e.amount;
    }
    final DateTime start = DateTime.parse(
      dateAtPeriodDay(months.first, d.monthStart, 1),
    );
    final DateTime end = DateTime.parse(
      dateAtPeriodDay(
        months.last,
        d.monthStart,
        periodLength(months.last, d.monthStart),
      ),
    );
    final DateTime today = DateTime.now();
    final DateTime upto = today.isBefore(end)
        ? DateTime(today.year, today.month, today.day)
        : end;
    // Twelve month names across 336 points do not fit: every other month is
    // labelled on a year, every one of them on a quarter or less.
    final int tickEvery = months.length > 6 ? 2 : 1;
    final Map<String, String> monthTick = <String, String>{};
    for (int i = 0; i < months.length; i++) {
      if (i % tickEvery != 0) continue;
      final String m = months[i];
      final int mm = int.tryParse(m.split('-').last) ?? 1;
      monthTick[dateAtPeriodDay(m, d.monthStart, 1)] = ar
          ? kMonthNamesAr[(mm - 1).clamp(0, 11)]
          : kMonthNames[(mm - 1).clamp(0, 11)];
    }
    final List<ChartPoint> points = <ChartPoint>[];
    double running = 0;
    for (
      DateTime day = start;
      !day.isAfter(upto);
      day = day.add(const Duration(days: 1))
    ) {
      final String key =
          '${day.year}-${day.month.toString().padLeft(2, '0')}-'
          '${day.day.toString().padLeft(2, '0')}';
      running += perDay[key] ?? 0;
      // A month is labelled by its name on its first day, so the axis says
      // which month it is instead of a bare 12 that could be a value. Inside
      // one month the days carry the axis, since a single month name over the
      // whole width says nothing.
      final String tick = _range == 1
          ? (day.day == 1 || day.day % 5 == 0 ? '${day.day}' : '')
          : (monthTick[key] ?? '');
      points.add(ChartPoint(a: 0, b: running, tick: tick));
    }

    // Top five categories, the rest folded into one "other" row.
    final List<MapEntry<String, double>> sorted = _categoryRows(
      d,
      months,
      ar,
      t,
    );
    final List<MapEntry<String, double>> catRows = <MapEntry<String, double>>[];
    final List<String> catIds = <String>[];
    double tail = 0;
    for (int i = 0; i < sorted.length; i++) {
      if (i < 5) {
        catRows.add(
          MapEntry<String, double>(
            d.categoryOf(sorted[i].key)?.name(ar) ?? t.otherLabel,
            sorted[i].value,
          ),
        );
        catIds.add(sorted[i].key);
      } else {
        tail += sorted[i].value;
      }
    }
    if (tail > 0) {
      catRows.add(MapEntry<String, double>(t.otherLabel, tail));
      catIds.add('');
    }
    final double catTotal = catRows.fold<double>(
      0,
      (double a, MapEntry<String, double> e) => a + e.value,
    );

    // By account, in the same mode: what left each account, or what landed in it.
    final Map<String, double> byAccount = <String, double>{};
    for (final Entry e in d.entries) {
      if (e.type != _type || !months.contains(e.month) || !_counts(d, e)) continue;
      byAccount[e.accountId] = (byAccount[e.accountId] ?? 0) + e.amount;
    }
    final List<MapEntry<String, double>> accountRows =
        <MapEntry<String, double>>[];
    for (final Account a in d.accounts) {
      final double v = byAccount[a.id] ?? 0;
      if (v > 0) accountRows.add(MapEntry<String, double>(a.name, v));
    }
    accountRows.sort(
      (MapEntry<String, double> a, MapEntry<String, double> b) =>
          b.value.compareTo(a.value),
    );

    // The five biggest single entries of this mode.
    final List<Entry> biggest =
        d.entries
            .where((Entry e) => e.type == _type && months.contains(e.month))
            .toList()
          ..sort((Entry a, Entry b) => b.amount.compareTo(a.amount));
    final List<Entry> biggestTop = biggest.take(5).toList();

    final int todayDay = DateTime.now().day;
    final String modeWord = _incomeMode ? t.incomes : t.expenses;

    // The daily figure divides by the days the period has actually covered, so
    // a month halfway through reads honestly instead of looking thin.
    final List<String> firstParts = months.first.split('-');
    final List<String> lastParts = months.last.split('-');
    final DateTime periodStart = DateTime(
      int.parse(firstParts[0]),
      int.parse(firstParts[1]),
      1,
    );
    final DateTime periodEnd = DateTime(
      int.parse(lastParts[0]),
      int.parse(lastParts[1]) + 1,
      0,
    );
    final DateTime avgNow = DateTime.now();
    final DateTime countedTo = avgNow.isBefore(periodEnd) ? avgNow : periodEnd;
    final int coveredDays = countedTo.difference(periodStart).inDays + 1;
    final double? daily = coveredDays <= 0 ? null : modeTotal / coveredDays;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      // The shell owns the only bottom clearance; see Space.addButtonClear.
      padding: EdgeInsets.zero,
      children: <Widget>[
        TopBar(
          title: t.analysis,
          subtitle: '$modeWord · ${t.rangeLabel(_range)}',
          actions: <Widget>[const ProfileButton()],
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.page),
          child: ModeTabs(
            options: <String>[t.expenses, t.incomes],
            index: _incomeMode ? 1 : 0,
            onChanged: (int i) => setState(() => _incomeMode = i == 1),
          ),
        ),
        const SizedBox(height: 12),
        MonthBar(
          // The label describes the period the numbers describe. It read the
          // calendar month ("November 2026") over a 25 Nov - 24 Dec period, and
          // the arrows had no handler, so the screen could not move either.
          label: periodLabel(d.month, d.settings.monthStart, ar: ar),
          onPrev: () => widget.store.shiftMonth(-1),
          onNext: () => widget.store.shiftMonth(1),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.page),
          child: SegmentedControl(
            options: <String>[for (final int n in _ranges) t.rangeLabel(n)],
            index: _ranges.indexOf(_range),
            onChanged: (int i) => setState(() => _range = _ranges[i]),
          ),
        ),
        // The chart plots the series the switch is about, so a salary spike
        // never flattens a month of spending and vice versa.
        // No head: the tab above already says which series this is, and the
        // word appeared three times in one column of the screen.
        CanvasSection(
          label: '',
          child: empty
              ? Text(
                  t.anEmpty,
                  style: MoneyText.base(
                    p,
                    size: 12.5,
                    color: p.ink3,
                    height: 1.45,
                    tracking: 0,
                  ),
                )
              : _range == 1
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SpendCurveChart(
                      points: points,
                      color: seriesColor,
                      p: p,
                    ),
                    const SizedBox(height: 8),
                    CurveAxis(points: points, p: p),
                    const SizedBox(height: 10),
                    // The average sits with the curve it belongs to, and says
                    // which days it is an average of: on the 3rd a figure over
                    // a whole month is a lie, and on the 30th it is the truth.
                    Text(
                      t.avgPerDay(formatMoney(daily ?? 0), coveredDays),
                      style: MoneyText.base(
                        p,
                        size: 11,
                        w: FontWeight.w500,
                        color: p.ink3,
                        height: 1.2,
                        tracking: 0,
                      ),
                    ),
                  ],
                )
              : LineChart(
                  points: points,
                  color: seriesColor,
                  height: 148,
                  scaleLabel: formatMoney(
                    points.fold<double>(
                      0,
                      (double a, ChartPoint c) => c.b > a ? c.b : a,
                    ),
                  ),
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.page, 28, Space.page, 0),
          child: Column(
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: _Stat(
                      label: t.income,
                      value: _money(formatMoney(income)),
                      color: p.pos,
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 46,
                    color: p.ring,
                    margin: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  Expanded(
                    child: _Stat(label: t.spent, value: _money(formatMoney(spent))),
                  ),
                ],
              ),
              Container(
                height: 1,
                color: p.ring,
                margin: const EdgeInsets.symmetric(vertical: 16),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: _Stat(
                      label: t.anNet,
                      value: _money(formatMoney(net)),
                      color: net < 0 ? p.neg : p.pos,
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 46,
                    color: p.ring,
                    margin: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  Expanded(
                    child: _Stat(
                      label: t.anSavings,
                      value: rate == null ? '-' : '$rate%',
                      sub: t.anOfIncome,
                      color: (rate ?? 0) < 0 ? p.neg : null,
                    ),
                  ),
                ],
              ),
              // Spending in another currency is named here rather than folded
              // into the figure above it or dropped from the screen: a month
              // with a dollar expense in it is not a month with nothing spent,
              // and this screen used to say "no entries" while Home said 600.
              if (d.otherCurrencySpend.isNotEmpty) ...<Widget>[
                Container(
                  height: 1,
                  color: p.ring,
                  margin: const EdgeInsets.symmetric(vertical: 16),
                ),
                Text(
                  <String>[
                    for (final MapEntry<String, double> o in d.otherCurrencySpend)
                      t.plusSpent(
                        '${formatMoney(o.value)} ${currencyWord(o.key, ar)}',
                      ),
                  ].join(' · '),
                  style: MoneyText.base(
                    p,
                    size: 12,
                    color: p.ink3,
                    height: 1.4,
                    tracking: 0,
                  ),
                ),
              ],
              // The daily figure is said once. Over one month the line under
              // the curve already carries it, with the days it is an average
              // of, so the cell here would be the same number twice on one
              // screen - and it sat in half a row, with an empty twin beside
              // it, which reads as a value that failed to load. Over three,
              // six or twelve months there is no curve caption, so the cell
              // stands alone at the width it has: one figure, one row.
              if (daily != null && _range != 1) ...<Widget>[
                Container(
                  height: 1,
                  color: p.ring,
                  margin: const EdgeInsets.symmetric(vertical: 16),
                ),
                // Full width, and its text on the leading edge: the parent
                // column centres what it is given, so a bare stat would sit
                // in the middle of the page, off the grid the two rows above
                // it are built on.
                SizedBox(
                  width: double.infinity,
                  child: _Stat(
                    label: _incomeMode ? t.dailyIncome : t.dailySpend,
                    value: _money(formatMoney(daily)),
                    sub: t.overDays(coveredDays),
                    color: _incomeMode ? p.pos : null,
                  ),
                ),
              ],
            ],
          ),
        ),
        CanvasSection(
          // The period sits in the head rather than at the edge, where the
          // floating Add button covers it in one of the two languages.
          label:
              '${_incomeMode ? t.anByCategoryIncome : t.anByCategory} · ${t.rangeLabel(months.length)}',
          child: catRows.isEmpty
              ? Text(
                  t.anEmpty,
                  style: MoneyText.base(
                    p,
                    size: 12.5,
                    color: p.ink3,
                    height: 1.45,
                    tracking: 0,
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    CategoryBar(
                      values: catRows
                          .map((MapEntry<String, double> e) => e.value)
                          .toList(),
                      total: catTotal,
                      colors: <Color>[
                        for (final String id in catIds) categoryColor(id),
                      ],
                    ),
                    const SizedBox(height: 14),
                    for (int i = 0; i < catRows.length; i++)
                      CategoryShareRow(
                        name: catRows[i].key,
                        value: catRows[i].value,
                        share: catTotal <= 0 ? 0 : catRows[i].value / catTotal,
                        color: categoryColor(catIds[i]),
                        icon: catIds[i].isEmpty
                            ? Icons.more_horiz_rounded
                            : categoryIcon(
                                d.categoryOf(catIds[i])?.icon ?? catIds[i],
                                categoryId: catIds[i],
                              ),
                        showTop: i > 0,
                      ),
                  ],
                ),
        ),
        if (accountRows.length > 1)
          CanvasSection(
            label: _incomeMode ? t.anByAccountIncome : t.anByAccount,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (int i = 0; i < accountRows.length; i++)
                  CategoryShareRow(
                    name: accountRows[i].key,
                    value: accountRows[i].value,
                    share: modeTotal <= 0
                        ? 0
                        : accountRows[i].value / modeTotal,
                    color: kCategoryHues[i % kCategoryHues.length],
                    showTop: i > 0,
                  ),
              ],
            ),
          ),
        if (biggestTop.isNotEmpty)
          CanvasSection(
            label: t.anBiggest,
            child: Column(
              children: <Widget>[
                for (int i = 0; i < biggestTop.length; i++)
                  MoneyRow(
                    title:
                        d.categoryOf(biggestTop[i].categoryId)?.name(ar) ??
                        t.otherLabel,
                    // The note is skipped when it just repeats the category
                    // ("Salary" under Salary), which demo data does a lot.
                    sub: <String>[
                      _dayLabel(biggestTop[i].date, ar),
                      _sameAsCategory(d, biggestTop[i])
                          ? ''
                          : biggestTop[i].merchant,
                    ].where((String s) => s.isNotEmpty).join(' · '),
                    amount: _money(formatMoney(biggestTop[i].amount)),
                    isIncome: _incomeMode,
                    showTop: i > 0,
                  ),
              ],
            ),
          ),
        CanvasSection(
          label: _openMain.isEmpty
              ? (_incomeMode ? t.anTrendsIncome : t.anTrends)
              : (d.categoryOf(_openMain)?.name(ar) ?? t.anTrends),
          trailing: _openMain.isEmpty ? null : t.allLabel,
          onTrailing: _openMain.isEmpty
              ? null
              : () => setState(() => _openMain = ''),
          child: catRows.isEmpty
              ? Text(
                  t.anEmpty,
                  style: MoneyText.base(
                    p,
                    size: 12.5,
                    color: p.ink3,
                    height: 1.45,
                    tracking: 0,
                  ),
                )
              : Column(
                  children: <Widget>[
                    for (int i = 0; i < catRows.length; i++)
                      _TrendRow(
                        name: catRows[i].key,
                        color: categoryColor(catIds[i]),
                        icon: catIds[i].isEmpty
                            ? Icons.more_horiz_rounded
                            : categoryIcon(
                                d.categoryOf(catIds[i])?.icon ?? catIds[i],
                                categoryId: catIds[i],
                              ),
                        value: catRows[i].value,
                        delta: catIds[i].isEmpty
                            ? null
                            : _categoryDelta(
                                d,
                                catIds[i],
                                todayDay,
                                asChild: _openMain.isNotEmpty,
                              ),
                        upIsGood: _incomeMode,
                        showTop: i > 0,
                        // A main category with rows under it opens; a leaf does
                        // not, so the chevron only appears where there is more.
                        onTap:
                            _openMain.isNotEmpty ||
                                catIds[i].isEmpty ||
                                d.childrenOf(catIds[i]).isEmpty
                            ? null
                            : () => setState(() => _openMain = catIds[i]),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.color, this.sub});
  final String label;
  final String value;
  final Color? color;
  final String? sub;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label.toUpperCase(), style: MoneyText.label(p)),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                value,
                style: MoneyText.base(
                  p,
                  size: 19,
                  w: FontWeight.w700,
                  color: color ?? p.ink,
                  height: 1.15,
                  tracking: -0.02,
                ),
              ),
            ),
          ),
          if (sub != null) ...<Widget>[
            const SizedBox(height: 3),
            Text(
              sub!,
              style: MoneyText.base(
                p,
                size: 11,
                color: p.ink3,
                height: 1.2,
                tracking: 0,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TrendRow extends StatelessWidget {
  const _TrendRow({
    required this.name,
    required this.color,
    required this.value,
    required this.delta,
    required this.upIsGood,
    required this.showTop,
    this.onTap,
    this.icon,
  });

  /// The category's own mark, in its colour, where a category is named.
  final IconData? icon;

  /// Opens this row's sub-categories. Null on a row with nothing under it.
  final VoidCallback? onTap;
  final String name;
  final Color color;
  final double value;
  final int? delta;

  /// Whether a rise is the good outcome: spending down is good, income up is
  /// good. The arrow follows the number, the colour follows the meaning.
  final bool upIsGood;
  final bool showTop;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    final Color deltaColor = delta == null
        ? p.ink3
        : ((delta! > 0) == upIsGood ? p.pos : p.neg);
    final Widget row = Container(
      constraints: const BoxConstraints(minHeight: 44),
      decoration: BoxDecoration(
        border: showTop ? Border(top: BorderSide(color: p.ring)) : null,
      ),
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: <Widget>[
          if (icon != null)
            SizedBox(width: 18, child: Icon(icon, size: 15, color: color))
          else
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: MoneyText.base(
                p,
                size: 13,
                w: FontWeight.w500,
                height: 1.2,
                tracking: 0,
              ),
            ),
          ),
          if (delta != null && delta != 0)
            Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    delta! > 0
                        ? Icons.north_east_rounded
                        : Icons.south_east_rounded,
                    size: 12,
                    color: deltaColor,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    '${delta!.abs()}%',
                    style: MoneyText.base(
                      p,
                      size: 11.5,
                      w: FontWeight.w600,
                      color: deltaColor,
                      height: 1.2,
                      tracking: 0,
                    ),
                  ),
                ],
              ),
            )
          else if (delta == 0)
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                '0%',
                style: MoneyText.base(
                  p,
                  size: 11.5,
                  w: FontWeight.w600,
                  color: p.ink3,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
            ),
          const SizedBox(width: 12),
          SizedBox(
            width: 66,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                '${formatMoney(value)} ${currencyLabel(MoneyStore.active?.data.moneyCurrency ?? 'EGP', MoneyScope.of(context).rtl)}',
                textAlign: TextAlign.end,
                style: MoneyText.base(
                  p,
                  size: 13,
                  w: FontWeight.w600,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
            ),
          ),
          if (onTap != null) ...<Widget>[
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, size: 16, color: p.ink3),
          ],
        ],
      ),
    );
    if (onTap == null) return row;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: row,
    );
  }
}
