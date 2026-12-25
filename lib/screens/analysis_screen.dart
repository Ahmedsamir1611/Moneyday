import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/format.dart';
import '../data/models.dart';
import '../data/period.dart';
import '../data/store.dart';
import '../design/account_state.dart';
import '../design/components.dart';
import '../design/motion.dart';
import '../design/trend_chart.dart';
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
  /// Review only: draw the running total instead of the day's own spending, so
  /// both shapes can be put in front of him in one capture. Never set by the
  /// app itself.
  static bool cumulativeChart = false;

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

  /// Whether this row belongs to the range the screen is showing.
  ///
  /// The row's own DATE decides, in the same period arithmetic the totals at
  /// the top use. It used to compare the stored `month` string, and a row the
  /// automation wrote carried the calendar month instead of the period key - so
  /// the header counted a 70 income the sections below could not see, and the
  /// screen said "No entries in this range yet" over it.
  ///
  /// A transfer is a row like any other here: it is a real category and real
  /// money. Only the runway and the biggest-expenses list set it aside.
  bool _inRange(MoneyData d, Entry e, List<String> months) {
    // A move between his own accounts is not income and not spending, and it
    // is left out of every total here so "Transfer" cannot become the biggest
    // category of a month in which he only moved his own money. Everything
    // else is a real row, whatever its category is called.
    if (d.isInternalTransfer(e)) return false;
    final bool side = e.isTransfer
        ? _type == 'out' // a transfer out of his accounts left one of them
        : e.type == _type;
    if (!side) return false;
    for (final String m in months) {
      if (d.inPeriod(m, e)) return true;
    }
    return false;
  }

  /// The same length of time just before the period on screen: one month back
  /// for a month, three for three. The comparison under the total has to be
  /// against the stretch he would otherwise be looking at, not against a
  /// calendar month that happens to end on the same day.
  double _previousTotal(MoneyData d, List<String> months) {
    final List<String> prev = <String>[
      for (int i = months.length; i >= 1; i--)
        shiftPeriodKey(months.first, -i),
    ];
    double total = 0;
    for (final Entry e in d.entries) {
      // The same rule the period itself is summed with, so the comparison is
      // like for like: a move between his own accounts is in neither.
      if (_inRange(d, e, prev)) total += e.amount;
    }
    return total;
  }

  /// Everything of one type in one month.
  double _totalIn(MoneyData d, String month, String type) {
    double v = 0;
    for (final Entry e in d.entries) {
      if (d.inPeriod(month, e) && e.type == type && _counts(d, e))
        v += e.amount;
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

  /// The period as he writes it, over however many months the range covers:
  /// 25 Nov - 24 Dec for one month, 25 Dec 2025 - 24 Nov 2026 for twelve. The
  /// label said one month's dates over a year's axis.
  String _spanLabel(MoneyData d, List<String> months, bool ar) {
    final DateTime start = periodStartOf(months.first, d.settings.monthStart);
    final DateTime end = periodEndOf(months.last, d.settings.monthStart);
    final bool sameYear = start.year == end.year;
    String name(DateTime t) {
      final String n = (ar ? kMonthNamesAr : kMonthNames)[(t.month - 1).clamp(0, 11)];
      return ar ? n : n.substring(0, 3);
    }
    String year(DateTime t) => ar ? localizeDigits('${t.year}') : '${t.year}';
    String day(DateTime t) => ar ? localizeDigits('${t.day}') : '${t.day}';
    // A month keeps its exact days, 25 to 24: he budgets from the 25th, and a
    // calendar month would name days he does not count.
    if (months.length == 1) {
      String one(DateTime t) =>
          sameYear ? '${day(t)} ${name(t)}' : '${day(t)} ${name(t)} ${year(t)}';
      return '${one(start)} - ${one(end)}';
    }
    // Three, six and twelve read month to month, first to last, still ending on
    // the 24th: "Sep - Dec", or "Sep 2025 - Dec 2026" when the window crosses a
    // year, the way he asked for it.
    return sameYear
        ? '${name(start)} - ${name(end)}'
        : '${name(start)} ${year(start)} - ${name(end)} ${year(end)}';
  }

  /// A month's name, for the bar that month owns. Nothing is skipped here: the
  /// bars are only the months that hold money, so there are few enough of them
  /// to name, and the painter drops a name only when it would sit on another.
  String _monthName(String month, bool ar) {
    final int m = int.tryParse(month.split('-').last) ?? 1;
    final String name = (ar ? kMonthNamesAr : kMonthNames)[(m - 1).clamp(0, 11)];
    return ar ? name : name.substring(0, 3);
  }

  /// Money with no category - which is what income is in his model - is named
  /// by where it came from. "Other categories" told him nothing; his salary and
  /// his freelance work are two different sources and read as two rows.
  static const String _srcPrefix = 'src:';

  String _rowName(MoneyData d, String key, bool ar, MoneyStrings t) {
    if (key.startsWith(_srcPrefix)) {
      final String m = key.substring(_srcPrefix.length);
      // Money with no source named is still income, not a category: "Other
      // categories" is a sentence about a tree this section is not about.
      return m.isEmpty ? t.incomeOne : m;
    }
    return d.categoryOf(key)?.name(ar) ?? t.otherLabel;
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
    // What decides the side is the ROW's type, never the tree its category
    // hangs from. A row whose category belongs to the other tree - income filed
    // under an expense category, which is what the automation writes when the
    // message only names a transfer - is grouped under its own category rather
    // than dropped. The tester's screen showed 70 of income above "No entries
    // in this range yet", and this was why.
    final Map<String, double> byCat = <String, double>{};
    final Map<String, double> byCatOpen = <String, double>{};
    for (final Entry e in d.entries) {
      if (!_inRange(d, e, months) || !_counts(d, e)) continue;
      final Category? cat = d.categoryOf(e.categoryId);
      Category? main = d.mainOf(cat);
      if (main != null && isIncomeTree(main) != (_type == 'in')) main = null;
      final String key = main?.id ??
          (e.categoryId.isNotEmpty
              ? e.categoryId
              : '$_srcPrefix${e.merchant.trim()}');
      byCat[key] = (byCat[key] ?? 0) + e.amount;
      if (main?.id == _openMain || e.categoryId == _openMain) {
        byCatOpen[e.categoryId] = (byCatOpen[e.categoryId] ?? 0) + e.amount;
      }
    }
    // Drilled into one category: its own rows. If that category no longer holds
    // anything, the whole list is shown instead of an empty screen under a
    // heading that says otherwise.
    if (_openMain.isNotEmpty && byCatOpen.isNotEmpty) {
      final List<MapEntry<String, double>> inside = byCatOpen.entries.toList()
        ..sort(
          (MapEntry<String, double> a, MapEntry<String, double> b) =>
              b.value.compareTo(a.value),
        );
      return inside;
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

  /// A number on the chart's scale, short enough to sit beside the plot: the
  /// scale is a ruler, not a figure he reads to the piastre.
  static String _tickText(double v) {
    String cut(double n) {
      final String s = n.toStringAsFixed(n == n.roundToDouble() ? 0 : 1);
      return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
    }

    if (v.abs() >= 1000000) return '${cut(v / 1000000)}m';
    if (v.abs() >= 1000) return '${cut(v / 1000)}k';
    return cut(v);
  }

  /// One figure in its own card: the shape direction B gives the numbers.
  Widget _figure(Palette p, Widget child) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: p.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: p.ring),
    ),
    child: child,
  );

  Widget build(BuildContext context) {
    final MoneyScope scope = MoneyScope.of(context);
    final Palette p = scope.palette;
    final MoneyStrings t = scope.strings;
    final MoneyData d = widget.store.data;
    final bool ar = t.ar;

    final List<String> months = _monthsBack(d.month, _range);
    // One series, one total. The tiles used to be summed from the period while
    // the line was summed from the days it drew, so a day outside the drawn
    // stretch - a row dated later in the period than today - counted in SPENT
    // and appeared nowhere on the chart: 10,656.77 under a line that topped out
    // at 10,386.27. The days are the only source now, and the tiles read their
    // sum.
    final String seriesMonth = months.last;
    final int seriesDays = periodLength(seriesMonth, d.monthStart);
    final List<double> daysOut = <double>[
      for (int i = 1; i <= seriesDays; i++)
        _totalOn(d, seriesMonth, i, 'out'),
    ];
    final List<double> daysIn = <double>[
      for (int i = 1; i <= seriesDays; i++)
        _totalOn(d, seriesMonth, i, 'in'),
    ];
    // One shape at every period, and one total for both: the bars are the
    // only source. Days for a month, weeks for three, months for six and
    // twelve. The line chart is gone from this screen - switching the period
    // used to change the language of the picture as well as its range.
    final DateTime spanStart = periodStartOf(
      months.first,
      d.settings.monthStart,
    );
    final DateTime spanEnd = periodEndOf(months.last, d.settings.monthStart);
    final int spanDays = spanEnd.difference(spanStart).inDays + 1;
    List<double> barsFor(String type) {
      if (_range == 1) {
        return type == 'in' ? daysIn : daysOut;
      }
      if (_range == 3) {
        // Weeks from the period's own first day, not from a calendar Monday:
        // the buckets have to cover exactly the stretch the total covers.
        final int weeks = (spanDays / 7).ceil();
        final List<double> out = List<double>.filled(weeks, 0);
        for (final Entry e in d.entries) {
          if (e.type != type || !_counts(d, e)) continue;
          final DateTime? at = DateTime.tryParse(e.date);
          if (at == null) continue;
          final int off = DateTime(
            at.year,
            at.month,
            at.day,
          ).difference(spanStart).inDays;
          if (off < 0 || off >= spanDays) continue;
          out[off ~/ 7] += e.amount;
        }
        return out;
      }
      return <double>[for (final String m in months) _totalIn(d, m, type)];
    }

    // A date under each bar. The bars are only the days, weeks or months that
    // hold money, laid side by side at equal width, so a month with five
    // spending days shows five bars he can compare instead of one tall bar and
    // twenty-nine invisible ones. The painter drops a date that would sit on
    // the one before it, so a busy month keeps as many dates as fit.
    final List<String> allLabels;
    if (_range == 1) {
      allLabels = <String>[
        for (int i = 1; i <= seriesDays; i++)
          shortDate(dateAtPeriodDay(seriesMonth, d.monthStart, i), ar: ar),
      ];
    } else if (_range == 3) {
      final int weeks = (spanDays / 7).ceil();
      allLabels = <String>[
        for (int i = 0; i < weeks; i++)
          shortDate(
            () {
              // A calendar day, not 24 hours at a time: the seventh day of a
              // bucket after the clock change is the day before otherwise, and
              // the label under the chart names it.
              final DateTime w = DateTime(
                spanStart.year,
                spanStart.month,
                spanStart.day + i * 7,
              );
              return '${w.year.toString().padLeft(4, '0')}-'
                  '${w.month.toString().padLeft(2, '0')}-'
                  '${w.day.toString().padLeft(2, '0')}';
            }(),
            ar: ar,
          ),
      ];
    } else {
      allLabels = <String>[for (final String m in months) _monthName(m, ar)];
    }
    // The whole period, quiet buckets included: the total and the line come
    // from the same buckets, so the figure on the card is the money the chart
    // draws.
    final List<double> allIn = barsFor('in');
    final List<double> allOut = barsFor('out');
    final double income = allIn.fold<double>(0, (double a, double b) => a + b);
    final double spent = allOut.fold<double>(0, (double a, double b) => a + b);
    final double net = income - spent;
    final int? rate = income > 0 ? (net / income * 100).round() : null;

    final double modeTotal = _incomeMode ? income : spent;
    final bool empty = modeTotal <= 0;
    final Color seriesColor = kAccent;

    // The line is the period's own buckets, quiet ones included: a curve that
    // skipped the empty days would draw a stretch of time that never happened.
    final List<double> series = _incomeMode ? allIn : allOut;
    int peakAt = 0;
    for (int i = 1; i < series.length; i++) {
      if (series[i] > series[peakAt]) peakAt = i;
    }
    final double peakValue = series.isEmpty ? 0 : series[peakAt];
    final String peakLabel = allLabels.isEmpty ||
            peakAt >= allLabels.length
        ? ''
        : allLabels[peakAt];

    // What the bubble says as a finger moves along the line. The amount is the
    // bucket's own - a quiet day answers zero rather than nothing - and the
    // name changes with the bucket: the date on a month, the week's range on
    // three months, the month itself on six and twelve.
    final List<String> bubbleLabels = <String>[
      for (int i = 0; i < series.length; i++)
        if (_range == 1)
          i < allLabels.length
              ? allLabels[i]
              : shortDate(
                  dateAtPeriodDay(seriesMonth, d.monthStart, i + 1),
                  ar: ar,
                )
        else if (_range == 3)
          () {
            final DateTime a0 = DateTime(
              spanStart.year,
              spanStart.month,
              spanStart.day + i * 7,
            );
            final DateTime b0 = DateTime(a0.year, a0.month, a0.day + 6);
            final DateTime last = b0.isAfter(spanEnd) ? spanEnd : b0;
            String ymd(DateTime x) =>
                '${x.year.toString().padLeft(4, '0')}-'
                '${x.month.toString().padLeft(2, '0')}-'
                '${x.day.toString().padLeft(2, '0')}';
            return '${shortDate(ymd(a0), ar: ar)} - ${shortDate(ymd(last), ar: ar)}';
          }()
        else if (i < months.length)
          _monthName(months[i], ar)
        else
          '',
    ];
    final List<String> bubbleValues = <String>[
      for (int i = 0; i < series.length; i++) _money(formatMoney(series[i])),
    ];

    // Against the previous stretch of the same length. Null when there was
    // nothing there to compare with: a percentage against zero is not a change,
    // it is a division by nothing.
    final double previous = _previousTotal(d, months);
    // His arithmetic: the change is divided by the larger of the two periods.
    // A rise from 500 to 1,000 is +50%, which is his 1,000-against-500 example;
    // a fall from 1,000 to 500 is -50%, an ordinary decrease rather than the
    // -100% the other base would print; a stretch with nothing before it is
    // 100%. One formula, no special cases, and it never passes -100%.
    final double bigger = math.max(modeTotal, previous);
    final double? deltaPct = bigger <= 0
        ? null
        : (modeTotal - previous) / bigger * 100;
    final bool deltaGood = deltaPct == null
        ? true
        : (_incomeMode ? deltaPct >= 0 : deltaPct <= 0);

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
            _rowName(d, sorted[i].key, ar, t),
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
    // A row with no category, or one whose category the document no longer
    // carries, still exists: it is counted as Uncategorised rather than
    // dropped. The tester's screen showed 70 of income above two sections that
    // said "No entries in this range yet", and the row was the whole 70.
    // The last net, for a row the document left with no category at all. It is
    // not the fix - the grouping above is - but a row is never dropped.
    if (catRows.isEmpty && modeTotal > 0) {
      catRows.add(MapEntry<String, double>(t.uncategorised, modeTotal));
      catIds.add('');
    }
    // One colour per slice, resolved against the others in this bar, so two
    // categories never share a colour in the same chart.
    final Map<String, Color> rowColors = categoryColors(catIds);

    final double catTotal = catRows.fold<double>(
      0,
      (double a, MapEntry<String, double> e) => a + e.value,
    );

    // By account, in the same mode: what left each account, or what landed in it.
    final Map<String, double> byAccount = <String, double>{};
    for (final Entry e in d.entries) {
      if (!_inRange(d, e, months) || !_counts(d, e)) continue;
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
            .where((Entry e) => _inRange(d, e, months))
            .toList()
          ..sort((Entry a, Entry b) => b.amount.compareTo(a.amount));
    final List<Entry> biggestTop = biggest.take(5).toList();

    final int todayDay = DateTime.now().day;
    final String modeWord = _incomeMode ? t.incomes : t.expenses;

    // The daily figure divides by the days the period has actually covered, so
    // a month halfway through reads honestly instead of looking thin.
    // The period the numbers describe, not the calendar months they are filed
    // under: a 25 Nov - 24 Dec period read as November divided by 30 when only
    // 27 days had happened.
    final DateTime periodStart = periodStartOf(
      months.first,
      d.settings.monthStart,
    );
    final DateTime periodEnd = periodEndOf(months.last, d.settings.monthStart);
    final DateTime nowDay = DateTime.now();
    final DateTime today = DateTime(nowDay.year, nowDay.month, nowDay.day);
    final DateTime countedTo = today.isBefore(periodEnd) ? today : periodEnd;
    final int coveredDays = countedTo.difference(periodStart).inDays + 1;
    final double? daily = coveredDays <= 0 ? null : modeTotal / coveredDays;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      // The Add button floats over this page, so the last card has to end
      // above it: the band the dock takes, plus the button's own height and a
      // margin, or the button sits on the Net figure he is reading.
      padding: EdgeInsets.only(
        bottom: Space.dockBand + bottomInset(context) + 64,
      ),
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
          label: _spanLabel(d, months, ar),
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
        // One card: the period's own figure, then the days that made it.
        // Direction B - the number leads, the chart is its evidence, and the
        // rest of the figures sit under it as a compact grid.
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.page, 14, Space.page, 0),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: p.ring),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        (_incomeMode ? t.income : t.spent).toUpperCase(),
                        style: MoneyText.label(p),
                      ),
                    ),
                    // The period the figure describes, on the card itself: the
                    // same label the arrows above carry, so a screenshot of the
                    // number always says what stretch of time it is.
                    Text(
                      _spanLabel(d, months, ar),
                      style: MoneyText.base(
                        p,
                        size: 10.5,
                        w: FontWeight.w500,
                        color: p.ink3,
                        height: 1.2,
                        tracking: 0,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  _money(formatMoney(modeTotal)),
                  style: MoneyText.base(
                    p,
                    size: 26,
                    w: FontWeight.w800,
                    height: 1.1,
                    tracking: 0,
                  ),
                ),
                // Against the same length of time just before it. A rise in
                // spending is not good news, so the colour follows the meaning
                // and only the arrow follows the direction.
                const SizedBox(height: 5),
                // Always drawn, on every period: a figure with no comparison
                // beside it reads as a screen that forgot to draw one. When the
                // stretch before held nothing, the line says so instead of
                // dividing by zero.
                Row(
                  children: <Widget>[
                    if (deltaPct != null && previous > 0) ...<Widget>[
                      Icon(
                        deltaPct >= 0
                            ? Icons.trending_up_rounded
                            : Icons.trending_down_rounded,
                        size: 14,
                        color: deltaGood ? p.pos : p.neg,
                      ),
                      const SizedBox(width: 4),
                    ],
                    Flexible(
                      child: Text(
                        deltaPct == null
                            ? t.anNoPrevious(months.length)
                            : t.anVsPrevious(
                                '${deltaPct >= 0 ? '+' : ''}${formatMoney(deltaPct.abs())}%',
                                months.length,
                                previous: previous <= 0
                                    ? null
                                    : '${formatMoney(previous)} ${currencyLabel(d.moneyCurrency, ar)}',
                              ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: MoneyText.base(
                          p,
                          size: 11,
                          w: FontWeight.w600,
                          color: deltaPct == null
                              ? p.ink3
                              : (deltaGood ? p.pos : p.neg),
                          height: 1.2,
                          tracking: 0,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (empty)
                  Text(
                    t.anEmpty,
                    style: MoneyText.base(
                      p,
                      size: 12.5,
                      color: p.ink3,
                      height: 1.45,
                      tracking: 0,
                    ),
                  )
                else
                  TrendChart(
                    values: series,
                    labels: allLabels,
                    color: seriesColor,
                    rtl: ar,
                    height: 138,
                    tickLabel: (double v) => ar
                        ? localizeDigits(_tickText(v))
                        : _tickText(v),
                    tooltipValue: _money(formatMoney(peakValue)),
                    tooltipLabel: peakLabel,
                    bubbleValues: bubbleValues,
                    bubbleLabels: bubbleLabels,
                    // Where the stretch ends, at the far edge of the axis.
                    endLabel: shortDate(
                      dateAtPeriodDay(
                        months.last,
                        d.settings.monthStart,
                        periodLength(months.last, d.settings.monthStart),
                      ),
                      ar: ar,
                    ),
                  ),
              ],
            ),
          ),
        ),
        // The figures, as direction B draws them: a card each, two by two, and
        // the one that answers "how much came in" larger than the rest, so the
        // eye has somewhere to land instead of four equal boxes.
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.page, 10, Space.page, 0),
          child: Column(
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: _figure(
                      p,
                      _Stat(
                        // The tab he is on decides what leads. On Income the
                        // hero is the income, so the tile that answers "and
                        // what went out" is the spending.
                        label: _incomeMode ? t.spent : t.income,
                        value: _money(
                          formatMoney(_incomeMode ? spent : income),
                        ),
                        color: _incomeMode ? p.ink : p.pos,
                        icon: _incomeMode
                            ? Icons.trending_down_rounded
                            : Icons.trending_up_rounded,
                        iconColor: _incomeMode ? p.neg : p.pos,
                        lead: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _figure(
                      p,
                      _Stat(
                        label: t.anNet,
                        value: _money(formatMoney(net)),
                        color: net < 0 ? p.neg : p.pos,
                        icon: Icons.arrow_forward_rounded,
                        iconColor: net < 0 ? p.neg : p.pos,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: _figure(
                      p,
                      _Stat(
                        label: t.anSavings,
                        value: rate != null && rate >= 0
                            ? '${formatCount(rate)}%'
                            : '—',
                        sub: t.anOfIncome,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _figure(
                      p,
                      _Stat(
                        label: t.daily,
                        value: daily == null
                            ? '—'
                            : _money(formatMoney(daily)),
                        sub: t.overDays(coveredDays),
                      ),
                    ),
                  ),
                ],
              ),
              // Spending in another currency is named here rather than folded
              // into the figures above or dropped from the screen: a month with
              // a dollar expense in it is not a month with nothing spent, and
              // this screen used to say "no entries" while Home said 600.
              if (d.otherCurrencySpend.isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                Text(
                  <String>[
                    for (final MapEntry<String, double> o
                        in d.otherCurrencySpend)
                      t.plusSpent(
                        '${formatMoney(o.value)} ${currencyWord(o.key, ar)}',
                      ),
                  ].join(' · '),
                  style: MoneyText.base(
                    p,
                    size: 11.5,
                    w: FontWeight.w500,
                    color: p.ink3,
                    height: 1.4,
                    tracking: 0,
                  ),
                ),
              ],
            ],
          ),
        ),
        CanvasSection(
          // The period sits in the head rather than at the edge, where the
          // floating Add button covers it in one of the two languages.
          label: _incomeMode
              ? '${t.anByCategoryIncome} · ${months.length == 1 ? t.rangeLabel(1) : '${formatCount(months.length)} ${t.anMonthsShort}'}'
              : '${t.anByCategory} · ${months.length == 1 ? t.rangeLabel(1) : '${formatCount(months.length)} ${t.anMonthsShort}'}',
          child: accountPending(widget.store) && catRows.isEmpty
              ? AccountPending(
                  store: widget.store,
                  p: p,
                  t: t,
                  kind: SkeletonKind.analysis,
                )
              : catRows.isEmpty && empty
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
                        for (final String id in catIds) rowColors[id]!,
                      ],
                    ),
                    const SizedBox(height: 14),
                    for (int i = 0; i < catRows.length; i++)
                      CategoryShareRow(
                        name: catRows[i].key,
                        value: catRows[i].value,
                        share: catTotal <= 0 ? 0 : catRows[i].value / catTotal,
                        color: rowColors[catIds[i]]!,
                        icon: catIds[i].isEmpty ||
                                catIds[i].startsWith(_srcPrefix)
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
        if (accountRows.isNotEmpty)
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
                    title: d.categoryOf(biggestTop[i].categoryId)?.name(ar) ??
                        (biggestTop[i].merchant.trim().isNotEmpty
                            ? biggestTop[i].merchant.trim()
                            : (biggestTop[i].type == 'in'
                                  ? t.incomeOne
                                  : t.otherLabel)),
                    // The note is skipped when it just repeats the category
                    // ("Salary" under Salary), which demo data does a lot.
                    sub: <String>[
                      _dayLabel(biggestTop[i].date, ar),
                      // The account the row touched, which is what his own
                      // design puts under the name. A row with no account keeps
                      // the merchant rather than an empty half-line.
                      d.accountOf(biggestTop[i].accountId)?.name ??
                          (_sameAsCategory(d, biggestTop[i])
                              ? ''
                              : biggestTop[i].merchant),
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
          child: catRows.isEmpty && empty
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
                        color: rowColors[catIds[i]]!,
                        icon: catIds[i].isEmpty ||
                                catIds[i].startsWith(_srcPrefix)
                            ? Icons.more_horiz_rounded
                            : categoryIcon(
                                d.categoryOf(catIds[i])?.icon ?? catIds[i],
                                categoryId: catIds[i],
                              ),
                        value: catRows[i].value,
                        delta: catIds[i].isEmpty ||
                                catIds[i].startsWith(_srcPrefix)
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
  const _Stat({
    required this.label,
    required this.value,
    this.color,
    this.sub,
    this.lead = false,
    this.icon,
    this.iconColor,
  });
  final String label;
  final String value;
  final Color? color;
  final String? sub;

  /// The small arrow beside the label: in for money that came in, out for
  /// money that left, a plain forward arrow for the figure that is neither.
  final IconData? icon;
  final Color? iconColor;

  /// The one figure that leads the grid: larger, heavier, and the only one that
  /// does, so the eye has somewhere to land.
  final bool lead;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              if (icon != null) ...<Widget>[
                Icon(icon, size: 13, color: iconColor ?? p.ink3),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MoneyText.label(p),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: FadeValue(
                value: value,
                style: MoneyText.base(
                  p,
                  size: lead ? 26 : 17,
                  w: lead ? FontWeight.w800 : FontWeight.w700,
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
                    '${formatCount(delta!.abs())}%',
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
                '${formatCount(0)}%',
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
            // Wide enough for "100.50 EGP" on one line: at 66 it wrapped the
            // currency under the figure, on both languages.
            width: 96,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                '${formatMoney(value)} ${currencyLabel(MoneyStore.active?.data.moneyCurrency ?? 'EGP', MoneyScope.of(context).rtl)}',
                textAlign: TextAlign.end,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.visible,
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
