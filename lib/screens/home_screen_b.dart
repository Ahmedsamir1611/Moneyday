import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/format.dart';
import '../data/models.dart';
import '../data/period.dart';
import '../data/store.dart';
import '../design/components.dart';
import '../design/theme.dart';
import '../design/motion.dart';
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
      // The add button floats above the dock, so the last block has to be able
      // to scroll clear of the button as well as of the dock. 212 cleared the
      // dock and left the last row of the accounts block behind the button.
      padding: EdgeInsets.only(bottom: 348 + bottomInset(context)),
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
        if (vsDelta != null ||
            savingsRate != null ||
            d.budgetTotal > 0 ||
            d.biggestExpenses().isNotEmpty)
          CanvasSection(
            label: t.insights,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    // What is left to spend this cycle, and how long is left to
                    // spend it: the one figure on this screen that answers
                    // "can I still do this".
                    if (d.budgetTotal > 0) ...<Widget>[
                      Expanded(
                        child: _Insight(
                          label: t.insightBudgetLeft,
                          value: formatMoney(
                            (d.budgetTotal - d.budgetSpent).abs(),
                          ),
                          color: d.budgetSpent > d.budgetTotal ? p.neg : null,
                          sub:
                              '${t.currency} · ${t.insightDaysLeft(d.daysLeft)}',
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 46,
                        color: p.ring,
                        margin: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                    ],
                    if (vsDelta != null) ...<Widget>[
                      Expanded(
                        child: _Insight(
                          label: t.vsLast,
                          value: '${vsDelta > 0 ? '+' : ''}$vsDelta%',
                          color: vsDelta > 0 ? p.neg : p.pos,
                          sub: '${t.lastMonthNote} ${formatMoney(lastSame)}',
                        ),
                      ),
                      if (savingsRate != null)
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
                // A cell that was dropped for lack of data says so, rather than
                // leaving the section looking half-built.
                if (vsDelta == null) ...<Widget>[
                  const SizedBox(height: 10),
                  Text(
                    t.insightNoComparison,
                    style: MoneyText.base(
                      p,
                      size: 11.5,
                      color: p.ink3,
                      height: 1.3,
                      tracking: 0,
                    ),
                  ),
                ],
                // The three biggest single payments of the cycle: the only
                // place the amounts are named one by one.
                if (d.biggestExpenses().isNotEmpty) ...<Widget>[
                  const SizedBox(height: 12),
                  Text(
                    t.insightBiggest.toUpperCase(),
                    style: MoneyText.label(p),
                  ),
                  const SizedBox(height: 6),
                  for (final Entry e in d.biggestExpenses())
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              <String>[
                                e.merchant.isNotEmpty
                                    ? e.merchant
                                    : (d.categoryOf(e.categoryId)?.name(ar) ??
                                          t.otherLabel),
                                shortDate(e.date, ar: ar),
                              ].join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: MoneyText.base(
                                p,
                                size: 12.5,
                                w: FontWeight.w500,
                                height: 1.25,
                                tracking: 0,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            formatMoney(e.amount),
                            style: MoneyText.base(
                              p,
                              size: 12.5,
                              w: FontWeight.w600,
                              height: 1.25,
                              tracking: 0,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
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
        // Account balances in the slot the Activity list used to hold, drawn
        // as a reading rather than a list of numbers: the total leads, one bar
        // splits it by account, and each account carries its share under it.
        if (reviewBalances && d.balanceAccounts.isNotEmpty)
          CanvasSection(
            label: t.balancesTitle,
            trailing: t.accounts,
            onTrailing: () => onSelectTab(5),
            child: _BalancesBlock(
              d: d,
              p: p,
              t: t,
              ar: ar,
              onOpen: () => onSelectTab(5),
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

/// The accounts block, read as a chart: the total leads, a pie splits it by
/// account, and each account sits under it with its share and its balance.
///
/// It draws itself in when Home opens, on the same short curve the rest of the
/// app uses, and a slice answers the finger: pressing one lifts it, names the
/// account with its share and its balance, and pressing it again - or anywhere
/// else - returns to the whole. A slice carries its account's initial as well
/// as its colour, so the pie reads without relying on colour, and an account
/// with nothing in it yet is a row, never a slice of width zero.
class _BalancesBlock extends StatefulWidget {
  const _BalancesBlock({
    required this.d,
    required this.p,
    required this.t,
    required this.ar,
    required this.onOpen,
  });

  final MoneyData d;
  final Palette p;
  final MoneyStrings t;
  final bool ar;
  final VoidCallback onOpen;

  @override
  State<_BalancesBlock> createState() => _BalancesBlockState();
}

class _BalancesBlockState extends State<_BalancesBlock>
    with SingleTickerProviderStateMixin {
  late final AnimationController _draw = AnimationController(
    vsync: this,
    duration: kCount,
  )..forward();

  /// Review hook only: `?pieanim=1` replays the draw-in every couple of
  /// seconds so it can be recorded from a headless browser. A release build has
  /// no query string, so this never runs on his phone.
  void _replayForReview() {
    if (!reviewPieAnim) return;
    Timer.periodic(const Duration(milliseconds: 2200), (Timer t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      _draw
        ..reset()
        ..forward();
    });
  }

  int? _selected;

  @override
  void initState() {
    super.initState();
    _replayForReview();
  }

  @override
  void dispose() {
    _draw.dispose();
    super.dispose();
  }

  List<Account> _holding(Map<String, double> money) => widget.d.balanceAccounts
      .where((Account a) => (money[a.id] ?? 0) > 0)
      .toList();

  void _tapSlice(
    Offset at,
    Size size,
    List<Account> holding,
    Map<String, double> money,
  ) {
    if (holding.isEmpty) return;
    final double total = money.values.fold<double>(
      0,
      (double a, double b) => a + b,
    );
    if (total <= 0) return;
    final Offset c = Offset(size.width / 2, size.height / 2);
    final Offset d = at - c;
    // Outside the pie: a press on the background returns to the whole.
    if (d.distance > size.width / 2 + 6) {
      setState(() => _selected = null);
      return;
    }
    double angle = math.atan2(d.dy, d.dx) + math.pi / 2;
    if (angle < 0) angle += 2 * math.pi;
    double run = 0;
    for (int i = 0; i < holding.length; i++) {
      run += (money[holding[i].id]! / total) * 2 * math.pi;
      if (angle <= run) {
        setState(() => _selected = _selected == i ? null : i);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = widget.p;
    final MoneyStrings t = widget.t;
    final MoneyData d = widget.d;
    final List<Account> accounts = d.balanceAccounts;
    final Map<String, double> money = <String, double>{
      for (final Account a in accounts)
        if (d.balanceOfAccount(a) != null) a.id: d.balanceOfAccount(a)!,
    };
    final double total = money.values.fold<double>(
      0,
      (double a, double b) => a + b,
    );
    final List<Account> holding = _holding(money);
    final Account? chosen = _selected != null && _selected! < holding.length
        ? holding[_selected!]
        : null;
    // A colour per account, taken by its place in his list rather than hashed
    // from its id: hashing gave Cash and Vodafone Cash the same green, and two
    // slices of one colour cannot be told apart. The order is his account
    // order, so an account keeps its colour between screens and sessions.
    final Map<String, Color> tint = <String, Color>{
      for (int i = 0; i < accounts.length; i++)
        accounts[i].id: kCategoryPalette[i % kCategoryPalette.length],
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // The figure that leads. When a slice is chosen, the account it belongs
        // to is named here with its share and its balance.
        if (chosen == null) ...<Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Text(
                formatMoney(total),
                style: MoneyText.base(
                  p,
                  size: 26,
                  w: FontWeight.w700,
                  height: 1.1,
                  tracking: -0.02,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                t.currency,
                style: MoneyText.base(
                  p,
                  size: 12,
                  w: FontWeight.w600,
                  color: p.ink3,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
            ],
          ),
        ] else ...<Widget>[
          Text(
            chosen.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: MoneyText.base(
              p,
              size: 13,
              w: FontWeight.w600,
              color: p.ink2,
              height: 1.2,
              tracking: 0,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Text(
                formatMoney(money[chosen.id] ?? 0),
                style: MoneyText.base(
                  p,
                  size: 24,
                  w: FontWeight.w700,
                  height: 1.1,
                  tracking: -0.02,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '${t.currency} · ${total > 0 ? ((money[chosen.id]! / total) * 100).round() : 0}%',
                style: MoneyText.base(
                  p,
                  size: 11.5,
                  w: FontWeight.w600,
                  color: p.ink3,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            SizedBox(
              width: 104,
              height: 104,
              child: LayoutBuilder(
                builder: (BuildContext c, BoxConstraints box) {
                  final Size size = Size(box.maxWidth, box.maxHeight);
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (TapDownDetails e) =>
                        _tapSlice(e.localPosition, size, holding, money),
                    child: AnimatedBuilder(
                      animation: _draw,
                      builder: (BuildContext c, Widget? _) => CustomPaint(
                        painter: _PiePainter(
                          values: <double>[
                            for (final Account a in holding) money[a.id]!,
                          ],
                          // The same map the legend and the rows read, so the
                          // pie and the legend cannot disagree.
                          colors: <Color>[
                            for (final Account a in holding) tint[a.id]!,
                          ],
                          labels: <String>[
                            for (final Account a in holding)
                              a.name.characters.first.toUpperCase(),
                          ],
                          track: p.track,
                          surface: p.surface,
                          progress: Curves.easeOutCubic.transform(_draw.value),
                          selected: _selected,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (int i = 0; i < holding.length; i++)
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () =>
                          setState(() => _selected = _selected == i ? null : i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: <Widget>[
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: tint[holding[i].id]!,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                holding[i].name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: MoneyText.base(
                                  p,
                                  size: 11.5,
                                  w: _selected == i
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: p.ink2,
                                  height: 1.2,
                                  tracking: 0,
                                ),
                              ),
                            ),
                            Text(
                              total > 0
                                  ? '${((money[holding[i].id]! / total) * 100).round()}%'
                                  : '',
                              style: MoneyText.base(
                                p,
                                size: 11,
                                w: FontWeight.w600,
                                color: p.ink3,
                                height: 1.2,
                                tracking: 0,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        for (final Account a in accounts)
          GestureDetector(
            onTap: widget.onOpen,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: tint[a.id]!,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      a.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MoneyText.base(
                        p,
                        size: 12.5,
                        w: FontWeight.w600,
                        height: 1.2,
                        tracking: -0.01,
                      ),
                    ),
                  ),
                  Text(
                    (d.balanceOfAccount(a) ?? 0) == 0
                        ? t.nothingInItYet
                        : formatMoney(d.balanceOfAccount(a)!),
                    style: MoneyText.base(
                      p,
                      size: 12.5,
                      w: FontWeight.w600,
                      color: (d.balanceOfAccount(a) ?? 0) == 0 ? p.ink3 : p.ink,
                      height: 1.2,
                      tracking: 0,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// One pie: a colour and an initial per account, a gap between slices so two
/// neighbours never read as one, the chosen slice lifted out of the ring, and
/// the whole thing drawn by [progress] so it arrives rather than appearing.
class _PiePainter extends CustomPainter {
  const _PiePainter({
    required this.values,
    required this.colors,
    required this.labels,
    required this.track,
    required this.surface,
    required this.progress,
    required this.selected,
  });
  final List<double> values;
  final List<Color> colors;
  final List<String> labels;
  final Color track;
  final Color surface;
  final double progress;
  final int? selected;

  @override
  void paint(Canvas canvas, Size size) {
    final double total = values.fold<double>(0, (double a, double b) => a + b);
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = size.width / 2;
    canvas.drawCircle(center, radius, Paint()..color = track);
    if (total <= 0 || progress <= 0) return;
    double start = -math.pi / 2;
    const double gap = 0.03;
    for (int i = 0; i < values.length; i++) {
      final double sweep = (values[i] / total) * 2 * math.pi * progress;
      if (sweep <= 0) continue;
      final bool on = selected == i;
      final double r = on ? radius : radius - 2;
      final Paint slice = Paint()..color = colors[i % colors.length];
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: r),
        start + gap / 2,
        (sweep - gap).clamp(0.0, 2 * math.pi),
        true,
        slice,
      );
      // The account's initial sits in its slice, so the pie is readable
      // without relying on colour.
      if (sweep > 0.28) {
        final double mid = start + sweep / 2;
        final Offset at =
            center + Offset(math.cos(mid), math.sin(mid)) * (r * 0.66);
        final TextPainter tp = TextPainter(
          text: TextSpan(
            text: labels[i % labels.length],
            style: const TextStyle(
              color: Colors.white,
              fontSize: 9,
              fontWeight: FontWeight.w700,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
      }
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_PiePainter old) =>
      old.progress != progress ||
      old.selected != selected ||
      old.values != values ||
      old.colors != colors;
}
