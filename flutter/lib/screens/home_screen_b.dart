import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/format.dart';
import '../data/models.dart';
import '../data/period.dart';
import '../data/store.dart';
import '../design/components.dart';
import '../design/motion.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import 'entry_page.dart';
import 'automation_page.dart';
import 'settings_page.dart';
import 'category_manage.dart';
import 'verify_page.dart';
import '../review.dart';

bool _settingsFired = false;
bool _catFired = false;

bool _automationFired = false;

bool _verifyFired = false;

bool _quickFired = false;

/// Home, in the approved B language.
///
/// One heavy surface: the accent hero. Everything under it is type, rows and
/// hairlines straight on the canvas, so the page has a hierarchy instead of
/// five equal cards. One split bar for the categories, quick actions with
/// colour and Expense leading, and a context line under the big number.
class HomeScreenB extends StatelessWidget {
  const HomeScreenB({
    super.key,
    required this.store,
    required this.onOpenActivity,
    required this.onSelectTab,
  });

  final MoneyStore store;
  final VoidCallback onOpenActivity;
  final ValueChanged<int> onSelectTab;

  @override
  Widget build(BuildContext context) {
    final MoneyScope scope = MoneyScope.of(context);
    final Palette p = scope.palette;
    final MoneyStrings t = scope.strings;
    final MoneyData d = store.data;
    final bool ar = t.ar;

    final DateTime now = DateTime.now();
    // The day counts inside the period he is looking at, not inside the
    // calendar month: a period that starts on the 25th is on its 20th day on
    // the 13th, and a finished one has had all of its days.
    final int day = math.max(d.daysElapsed, 1);
    // What is left to spend a day for the rest of the period. The bare spent-
    // per-day average is gone from this card: it was a number with no question
    // behind it, and he read it as advice.
    final int daysLeft = d.daysLeft;
    // What a day of the rest of the cycle can spend: what he HAS (across every
    // account) over the days left, which is the number the old card showed.
    final double perDayLeft = daysLeft <= 0
        ? d.totalBalance
        : d.totalBalance / daysLeft;
    final int periodDays = periodLength(d.month, d.settings.monthStart);

    final List<MapEntry<String, double>> ring = d.ringRows(
      ar: ar,
      otherLabel: t.otherLabel,
      max: 5,
    );
    final double ringTotal = ring.fold<double>(
      0,
      (double a, MapEntry<String, double> e) => a + e.value,
    );

    final List<VoidCallback> quickTaps = <VoidCallback>[
      () => showEntryPage(context, store: store, type: 'out'),
      () => showEntryPage(context, store: store, type: 'in'),
      () => showEntryPage(context, store: store, type: 'xfer'),
      () => onSelectTab(4),
    ];
    if (reviewAutomation && !_automationFired) {
      _automationFired = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        showAutomationPage(context, store: store);
      });
    }
    if (reviewVerifyOpen && !_verifyFired) {
      _verifyFired = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        showVerifyPage(context, store: store, gate: true);
      });
    }
    if (reviewSettings && !_settingsFired) {
      _settingsFired = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        showSettingsPage(context, store: store);
      });
    }
    if (reviewQuick.isNotEmpty && !_quickFired) {
      _quickFired = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final int i = <String>[
          'out',
          'in',
          'xfer',
          'budget',
        ].indexOf(reviewQuick);
        if (i >= 0) quickTaps[i]();
      });
    }

    if (reviewCatEdit.isNotEmpty && !_catFired) {
      _catFired = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Category? cat;
        for (final Category c in d.categories) {
          if (c.id == reviewCatEdit) cat = c;
        }
        if (cat == null) return;
        showCategoryEdit(
          context: context,
          store: store,
          p: p,
          t: t,
          ar: ar,
          cat: cat,
        );
      });
    }
    if ((reviewCatManage.isNotEmpty || reviewCatWalk.isNotEmpty) &&
        !_catFired) {
      _catFired = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final String id = reviewCatWalk.isNotEmpty
            ? reviewCatWalk
            : reviewCatManage;
        Category? cat;
        for (final Category c in d.categories) {
          if (c.id == id) cat = c;
        }
        if (cat == null) return;
        if (reviewCatWalk.isNotEmpty) {
          showCategoryDelete(
            context: context,
            store: store,
            p: p,
            t: t,
            ar: ar,
            cat: cat,
          );
        } else {
          showCategoryManage(
            context: context,
            store: store,
            p: p,
            t: t,
            ar: ar,
            cat: cat,
          );
        }
      });
    }

    final List<Entry> recent = List<Entry>.from(d.monthEntries)
      ..sort(
        (Entry a, Entry b) =>
            b.date == a.date ? b.id.compareTo(a.id) : b.date.compareTo(a.date),
      );
    final List<Entry> top = recent.take(4).toList();

    final List<MapEntry<Category, double>> budgetRows =
        <MapEntry<Category, double>>[];
    d.budgets.forEach((String id, double limit) {
      final Category? c = d.categoryOf(id);
      if (c == null) return;
      double spent = 0;
      for (final Entry e in d.monthEntries) {
        if (e.categoryId == id && !e.isIncome) spent += e.amount;
      }
      budgetRows.add(
        MapEntry<Category, double>(c, spent / (limit <= 0 ? 1 : limit)),
      );
    });

    // Insights: what changed against the same stretch of last month, and how
    // much of this month's income stayed. Both are facts this screen does not
    // already print: the biggest category is the first row of Where it went,
    // and the daily average is in the hero.
    final String prevMonth = shiftPeriodKey(d.month, -1);
    double lastSame = 0;
    for (final Entry e in d.entries) {
      if (e.type != 'out' || e.month != prevMonth) continue;
      if (periodDayOf(e.date, prevMonth, d.monthStart) > day) continue;
      lastSame += e.amount;
    }
    final int? vsDelta = lastSame > 0
        ? ((d.spent - lastSame) / lastSame * 100).round()
        : null;
    final int? savingsRate = d.income > 0
        ? ((d.income - d.spent) / d.income * 100).round()
        : null;

    // Coming up: the next fourteen days, then what falls due inside them.
    final String todayKey = _ymd(now);
    final List<String> strip = <String>[
      for (int i = 0; i < 14; i++)
        _ymd(DateTime(now.year, now.month, now.day + i)),
    ];
    final List<Bill> upcoming =
        d.bills
            .where((Bill b) => !b.paused && b.skippedMonth != d.month)
            .where((Bill b) => strip.contains(b.nextDue(todayKey)))
            .toList()
          ..sort(
            (Bill a, Bill b) =>
                a.nextDue(todayKey).compareTo(b.nextDue(todayKey)),
          );
    final Set<String> dueDays = <String>{
      for (final Bill b in upcoming) b.nextDue(todayKey),
    };

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.only(bottom: 212 + bottomInset(context)),
      children: <Widget>[
        TopBar(
          title: t.home,
          // A signed-in account never carries the demo note: there are no
          // demo numbers behind it.
          subtitle: store.usingDemoData && store.session != 'account'
              ? t.demoNote
              : t.balance,
          actions: <Widget>[
            AutomationButton(store: store),
            SettingsButton(store: store),
          ],
        ),
        const SizedBox(height: 6),
        // The one path where nothing was cleared behind his back: the seeded
        // rows are still here, said out loud, with the button that removes them.
        if (store.demoPendingClear) ...<Widget>[
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(Radii.panel),
              border: Border.all(color: p.warn.withValues(alpha: 0.5)),
            ),
            child: Row(
              children: <Widget>[
                Icon(Icons.info_outline_rounded, size: 17, color: p.warn),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    t.sampleNote,
                    style: MoneyText.base(
                      p,
                      size: 11.5,
                      w: FontWeight.w500,
                      color: p.ink2,
                      height: 1.35,
                      tracking: 0,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => store.clearSeededNow(),
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: p.surface2,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: p.ring),
                    ),
                    child: Text(
                      t.sampleClear,
                      style: MoneyText.base(
                        p,
                        size: 10.5,
                        w: FontWeight.w700,
                        color: p.ink,
                        height: 1.1,
                        tracking: 0,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        MonthBar(
          label: periodLabel(d.month, d.settings.monthStart, ar: ar),
          onPrev: () => store.shiftMonth(-1),
          onNext: () => store.shiftMonth(1),
        ),
        const SizedBox(height: 14),
        HeroCard(
          // The hero is what he has, and what a day of the rest of the cycle can
          // spend, the way the old card read it. The bad news - how far over the
          // cycle is - sits below in small warning text, not in the big number:
          // a large negative under "left over" told him nothing he could act on.
          label: t.balance,
          value: formatMoney(d.totalBalance),
          valueNumber: d.totalBalance,
          currency: t.currency,
          contextLine: t.daysLeftCycle(
            '${formatMoney(perDayLeft.roundToDouble())} ${t.currency}',
            daysLeft,
          ),
          progressLabel: t.dayOfCycle(
            math.min(d.daysElapsed, periodDays),
            periodDays,
          ),
          progress: periodDays <= 0 ? 0 : d.daysElapsed / periodDays,
          warningLine: d.balance < 0
              ? '${t.overBy} ${formatMoney(d.balance.abs())} ${t.ofIncome('${formatMoney(d.income)} ${t.currency}')}'
              : null,
          cells: <MapEntry<String, String>>[
            MapEntry<String, String>(t.income, formatMoney(d.income)),
            MapEntry<String, String>(t.spent, formatMoney(d.spent)),
          ],
          negative: false,
        ),
        const SizedBox(height: 4),
        _Actions(
          labels: <String>[t.expense, t.incomeOne, t.transfer, t.budgets],
          onTaps: quickTaps,
          icons: <IconData>[
            Icons.north_east_rounded,
            Icons.south_west_rounded,
            Icons.swap_horiz_rounded,
            Icons.pie_chart_rounded,
          ],
          hues: <Color>[
            kAccent,
            p.pos,
            const Color(0xFF7B5CF0),
            const Color(0xFF3FA9C9),
          ],
        ),
        CanvasSection(
          label: t.whereItWent,
          trailing: t.activity,
          onTrailing: onOpenActivity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (ring.isEmpty)
                Text(
                  t.noSpendingYet,
                  style: MoneyText.base(
                    p,
                    size: 12.5,
                    color: p.ink3,
                    height: 1.4,
                    tracking: 0,
                  ),
                )
              else ...<Widget>[
                CategoryBar(
                  values: ring
                      .map((MapEntry<String, double> e) => e.value)
                      .toList(),
                  total: ringTotal,
                  colors: <Color>[
                    for (final MapEntry<String, double> e in ring)
                      categoryColor(e.key),
                  ],
                ),
                const SizedBox(height: 14),
                for (int i = 0; i < ring.length; i++)
                  CategoryShareRow(
                    name: d.categoryOf(ring[i].key)?.name(ar) ?? t.otherLabel,
                    value: ring[i].value,
                    share: ringTotal <= 0 ? 0 : ring[i].value / ringTotal,
                    color: categoryColor(ring[i].key),
                    icon: categoryIcon(
                      d.categoryOf(ring[i].key)?.icon ?? ring[i].key,
                      categoryId: ring[i].key,
                    ),
                    showTop: i > 0,
                  ),
              ],
            ],
          ),
        ),
        // Insights only says something it actually knows. A comparison needs a
        // prior period to compare against, and a savings rate needs income; a
        // bare dash in either place reads as a broken screen, so the cell is
        // dropped and, when neither has anything to say, so is the section.
        if (vsDelta != null || savingsRate != null)
          CanvasSection(
            label: t.insights,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (vsDelta != null) ...<Widget>[
                  Expanded(
                    child: _Insight(
                      label: t.vsLast,
                      value: '${vsDelta > 0 ? '+' : ''}$vsDelta%',
                      color: vsDelta > 0 ? p.neg : p.pos,
                      sub: '${t.lastMonthNote} ${formatMoney(lastSame)}',
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 46,
                    color: p.ring,
                    margin: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                ],
                if (savingsRate != null)
                  Expanded(
                    child: _Insight(
                      label: t.anSavings,
                      value: '$savingsRate%',
                      sub: t.anOfIncome,
                    ),
                  ),
              ],
            ),
          ),
        CanvasSection(
          label: t.comingUp,
          trailing: t.bills,
          onTrailing: () => onSelectTab(3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              DayStrip(days: strip, dueDays: dueDays, today: todayKey, ar: ar),
              if (upcoming.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    t.nothingDue,
                    style: MoneyText.base(
                      p,
                      size: 12.5,
                      color: p.ink3,
                      height: 1.45,
                      tracking: 0,
                    ),
                  ),
                )
              else
                for (int i = 0; i < math.min(3, upcoming.length); i++)
                  _BillRow(
                    bill: upcoming[i],
                    due: upcoming[i].nextDue(todayKey),
                    paid: upcoming[i].isPaidFor(
                      upcoming[i].nextDue(todayKey).substring(0, 7),
                    ),
                    todayKey: todayKey,
                    ar: ar,
                    t: t,
                    p: p,
                  ),
            ],
          ),
        ),
        CanvasSection(
          label: t.budgetTitle,
          child: Column(
            children: <Widget>[
              for (int i = 0; i < budgetRows.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Row(
                    children: <Widget>[
                      SizedBox(
                        width: 104,
                        child: Text(
                          budgetRows[i].key.name(ar),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: MoneyText.base(
                            p,
                            size: 12.5,
                            w: FontWeight.w500,
                            color: p.ink2,
                            height: 1.2,
                            tracking: 0,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Bar(value: budgetRows[i].value, height: 4),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 34,
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            '${(budgetRows[i].value * 100).round()}%',
                            textAlign: TextAlign.end,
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
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        CanvasSection(
          label: t.activity,
          child: Column(
            children: <Widget>[
              for (int i = 0; i < top.length; i++)
                StaggerIn(
                  index: i,
                  child: MoneyRow(
                    title: top[i].merchant.isEmpty
                        ? (d.categoryOf(top[i].categoryId)?.name(ar) ?? '')
                        : top[i].merchant,
                    // Category and time only: the note is the title above, and
                    // when the note is just the category name it would print twice.
                    sub: <String>[
                      if (!_noteRepeats(top[i], d))
                        d.categoryOf(top[i].categoryId)?.name(ar) ?? '',
                      top[i].time,
                    ].where((String s) => s.isNotEmpty).join(' · '),
                    amount: formatMoney(top[i].amount),
                    isIncome: top[i].isIncome,
                    showTop: i > 0,
                  ),
                ),
            ],
          ),
        ),
        // Goals last: it is the least time-sensitive block on the screen and
        // it was taking the slot right under the hero.
        if (d.goals.isNotEmpty)
          CanvasSection(
            label: t.goal,
            child: _GoalBlock(
              name: d.goals.first.name,
              saved: d.goals.first.saved,
              target: d.goals.first.target,
              currency: t.currency,
              ofLabel: t.ofLabel,
            ),
          ),
      ],
    );
  }
}

String _ymd(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// One insight figure: small caps label, a big value, an optional figure under
/// it. Same rhythm as the figures on Analysis.
class _Insight extends StatelessWidget {
  const _Insight({
    required this.label,
    required this.value,
    this.color,
    this.sub,
  });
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
          Text(label.toUpperCase(), maxLines: 2, style: MoneyText.label(p)),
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
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                sub!,
                style: MoneyText.base(
                  p,
                  size: 11.5,
                  color: p.ink3,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One bill falling due: name, when, and the amount or a paid tag.
class _BillRow extends StatelessWidget {
  const _BillRow({
    required this.bill,
    required this.due,
    required this.paid,
    required this.todayKey,
    required this.ar,
    required this.t,
    required this.p,
  });
  final Bill bill;
  final String due;
  final bool paid;
  final String todayKey;
  final bool ar;
  final MoneyStrings t;
  final Palette p;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 52),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: p.ring)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  bill.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MoneyText.base(
                    p,
                    size: 13.5,
                    w: FontWeight.w600,
                    height: 1.25,
                    tracking: -0.01,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  due == todayKey
                      ? t.dueToday
                      : '${t.dueLabel} ${shortDate(due, ar: ar)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MoneyText.base(
                    p,
                    size: 11.5,
                    color: due == todayKey ? p.neg : p.ink3,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (paid) ...<Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: p.pos.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                t.paid,
                style: MoneyText.base(
                  p,
                  size: 10.5,
                  w: FontWeight.w700,
                  color: p.pos,
                  height: 1.1,
                  tracking: 0,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              formatMoney(bill.amount),
              style: MoneyText.base(
                p,
                size: 13.5,
                w: FontWeight.w600,
                color: paid ? p.ink3 : null,
                height: 1.2,
                tracking: 0,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

bool _noteRepeats(Entry e, MoneyData d) {
  if (e.merchant.isEmpty) return false;
  final Category? c = d.categoryOf(e.categoryId);
  if (c == null) return false;
  final String n = e.merchant.trim().toLowerCase();
  return n == c.en.trim().toLowerCase() || n == c.ar.trim().toLowerCase();
}

/// Expense leads as the filled accent action; the other three follow as
/// coloured tiles of their own hue.
class _Actions extends StatelessWidget {
  const _Actions({
    required this.labels,
    required this.icons,
    required this.hues,
    required this.onTaps,
  });
  final List<String> labels;
  final List<IconData> icons;
  final List<Color> hues;
  final List<VoidCallback> onTaps;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.page, 0, Space.page, 4),
      child: Row(
        children: <Widget>[
          Expanded(
            flex: 5,
            child: GestureDetector(
              onTap: onTaps[0],
              behavior: HitTestBehavior.opaque,
              child: Container(
                height: 60,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: const Alignment(-0.6, -1),
                    end: const Alignment(0.6, 1),
                    colors: <Color>[
                      Color.lerp(kAccent, Colors.white, 0.10)!,
                      kAccent,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: p.accentBloom,
                      blurRadius: 24,
                      spreadRadius: -12,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(icons[0], size: 19, color: Colors.white),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        labels[0],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: MoneyText.base(
                          p,
                          size: 12.5,
                          w: FontWeight.w600,
                          color: Colors.white,
                          height: 1,
                          tracking: 0,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          for (int i = 1; i < labels.length; i++) ...<Widget>[
            const SizedBox(width: 8),
            Expanded(
              flex: 3,
              child: GestureDetector(
                onTap: onTaps[i],
                behavior: HitTestBehavior.opaque,
                child: Container(
                  height: 60,
                  decoration: BoxDecoration(
                    color: hues[i].withValues(alpha: p.bright ? 0.10 : 0.14),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: hues[i].withValues(alpha: 0.28)),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(icons[i], size: 18, color: hues[i]),
                      const SizedBox(height: 6),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          labels[i],
                          maxLines: 1,
                          style: MoneyText.base(
                            p,
                            size: 9.5,
                            w: FontWeight.w600,
                            color: hues[i],
                            height: 1,
                            tracking: 0,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _GoalBlock extends StatelessWidget {
  const _GoalBlock({
    required this.name,
    required this.saved,
    required this.target,
    required this.currency,
    required this.ofLabel,
  });
  final String name;
  final double saved;
  final double target;
  final String currency;
  final String ofLabel;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    final double pct = target <= 0 ? 0 : (saved / target).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: MoneyText.base(
                  p,
                  size: 14.5,
                  w: FontWeight.w600,
                  height: 1.2,
                  tracking: -0.02,
                ),
              ),
            ),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                '${(pct * 100).round()}%',
                style: MoneyText.base(
                  p,
                  size: 12,
                  w: FontWeight.w600,
                  color: p.ink3,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Row(
          children: <Widget>[
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                formatMoney(saved),
                style: MoneyText.base(
                  p,
                  size: 12.5,
                  w: FontWeight.w600,
                  color: p.ink,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
            ),
            const SizedBox(width: 5),
            Text(
              ofLabel,
              style: MoneyText.base(
                p,
                size: 12.5,
                color: p.ink3,
                height: 1.2,
                tracking: 0,
              ),
            ),
            const SizedBox(width: 5),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                '${formatMoney(target)} $currency',
                style: MoneyText.base(
                  p,
                  size: 12.5,
                  color: p.ink3,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Bar(value: pct, height: 4),
      ],
    );
  }
}
