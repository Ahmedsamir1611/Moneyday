import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/format.dart';
import '../data/models.dart';
import '../data/period.dart';
import '../data/store.dart';
import '../design/account_state.dart';
import '../design/components.dart';
import '../design/theme.dart';
import '../data/bank_tints.dart';
import '../design/motion.dart';
import '../design/tokens.dart';
import 'accounts_screen.dart';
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
/// The quick actions' own colours in the light theme. The mint and the
/// sky-blue they used read at 2.9 and 2.5 to 1 on their own 10% wash, under the
/// 4.5 floor; these are the same hues, deep enough to read: 5.6, 6.0 and 5.3.
const Color kActionIncomeLight = Color(0xFF0B6B4F);
const Color kActionTransferLight = Color(0xFF5B3FC9);
const Color kActionBudgetLight = Color(0xFF186B82);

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
    // Nothing on this screen claims to be his data until the account has
    // answered: the sections keep their labels out of the way too, so the page
    // is a shape, not a page with holes in it.
    final bool pending = accountPending(store);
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
    // One idea per line. The big number is his balance, across every account,
    // all time. This line is the cycle: what this period's income has left
    // after this period's spending, over the days the period has left. Dividing
    // an all-time balance by the days left in a month was a third number with
    // no name.
    final double periodLeft = d.income - d.spent;
    final double perDayLeft = daysLeft <= 0
        ? periodLeft
        : periodLeft / daysLeft;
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
      // One currency only: the figure it is compared against is in the money's
      // currency, and adding a dollar month to a pound one would be a
      // percentage of nothing.
      if (d.currencyOfAccount(e.accountId) != d.moneyCurrency) continue;
      if (periodDayOf(e.date, prevMonth, d.monthStart) > day) continue;
      lastSame += e.amount;
    }
    final int? vsDelta = lastSame > 0
        ? ((d.spent - lastSame) / lastSame * 100).round()
        : null;
    final int? savingsRate = d.income > 0
        ? ((d.income - d.spent) / d.income * 100).round()
        : null;

    // The cycle he is actually in, and whether the screen is showing it. A
    // balance card and a next-fourteen-days strip belong to today, not to a
    // month he is browsing: showing today's balance under February's heading,
    // or December's dates under it, told him two things that were not true.
    final String currentPeriod = periodKeyOf(now, d.settings.monthStart);
    final bool onCurrentCycle = d.month == currentPeriod;

    // Coming up: the next fourteen days, then what falls due inside them.
    final String todayKey = _ymd(now);
    final List<String> strip = <String>[
      for (int i = 0; i < 14; i++)
        _ymd(DateTime(now.year, now.month, now.day + i)),
    ];
    final List<Bill> upcoming =
        d.bills.where((Bill b) => !b.paused && b.skippedMonth != d.month).where(
          (Bill b) {
            final String due = b.nextDue(todayKey);
            // A bill outside its own window is not coming up: not before it
            // starts, and not after it ends.
            if (due.isEmpty) return false;
            return strip.contains(due);
          },
        ).toList()..sort(
          (Bill a, Bill b) =>
              a.nextDue(todayKey).compareTo(b.nextDue(todayKey)),
        );
    final Set<String> dueDays = <String>{
      for (final Bill b in upcoming) b.nextDue(todayKey),
    };

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      // The pill floats over this list, and the add button floats above the
      // pill: the last block has to be able to come up clear of both, so the
      // end of the scroll is the button's room, not a band the list stops at.
      padding: EdgeInsets.only(bottom: Space.dockBand + bottomInset(context)),
      children: <Widget>[
        // The shape and the page are one slot, cross-fading in place: the
        // skeleton's blocks stand exactly where the real ones will, so nothing
        // climbs out from under anything when the account answers. No size
        // change, no slide - only opacity.
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 240),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          layoutBuilder: (Widget? current, List<Widget> previous) => Stack(
            alignment: AlignmentDirectional.topStart,
            children: <Widget>[...previous, if (current != null) current],
          ),
          transitionBuilder: (Widget child, Animation<double> a) =>
              FadeTransition(opacity: a, child: child),
          child: Column(
            key: ValueKey<bool>(pending),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: staggerList(<Widget>[
              TopBar(
                title: t.home,
                // The demo note is on whenever the ledger in front of him is the
                // seed rather than his own: the seed is loaded only by the review
                // hook, so a real account never shows it, and a screen that is
                // showing made-up numbers says so.
                subtitle: store.usingDemoData ? t.demoNote : t.balance,
                actions: <Widget>[
                  AutomationButton(store: store),
                  const ProfileButton(),
                ],
              ),
              const SizedBox(height: 6),
              // Before the account has answered, a shape where the numbers will be:
              // "No accounts yet" while the read is still in the air is the app
              // telling him he has nothing, which is not something it knows yet.
              if (accountPending(store))
                AccountPending(
                  store: store,
                  p: p,
                  t: t,
                  kind: SkeletonKind.home,
                )
              // A brand-new account has no accounts, so every number below is a zero
              // and there is nothing on this screen to do. This is the door: it makes
              // the first account here, and it is gone the moment one exists.
              else if (d.accounts.isEmpty)
                Semantics(
                  // Its own node, with its own children: without the container the
                  // whole card was merged into the page node and a screen reader read
                  // one long line, with nothing to press.
                  container: true,
                  explicitChildNodes: true,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      Space.page,
                      2,
                      Space.page,
                      12,
                    ),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                      decoration: BoxDecoration(
                        color: p.surface,
                        borderRadius: BorderRadius.circular(Radii.panel),
                        border: Border.all(color: p.ring),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Icon(
                                Icons.account_balance_wallet_rounded,
                                size: 18,
                                color: p.accentText,
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Text(
                                  t.noAccountsTitle,
                                  style: MoneyText.base(
                                    p,
                                    size: 14.5,
                                    w: FontWeight.w700,
                                    height: 1.2,
                                    tracking: 0,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            t.noAccountsBody,
                            style: MoneyText.base(
                              p,
                              size: 12,
                              w: FontWeight.w500,
                              color: p.ink2,
                              height: 1.45,
                              tracking: 0,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Semantics(
                            container: true,
                            button: true,
                            label: t.addAccount,
                            onTap: () =>
                                showAccountSheet(context, store: store),
                            excludeSemantics: true,
                            child: GestureDetector(
                              onTap: () =>
                                  showAccountSheet(context, store: store),
                              behavior: HitTestBehavior.opaque,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 11,
                                ),
                                decoration: BoxDecoration(
                                  color: kAccent,
                                  borderRadius: BorderRadius.circular(
                                    Radii.chip,
                                  ),
                                ),
                                child: Text(
                                  t.addAccount,
                                  style: MoneyText.base(
                                    p,
                                    size: 13,
                                    w: FontWeight.w700,
                                    color: Colors.white,
                                    height: 1.1,
                                    tracking: 0,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              // With no account at all there is no period and no balance: the screen
              // is the empty card and the four actions, and nothing dressed up as
              // data. Deleting the last account used to leave a full balance card
              // reading 0, 0, 0 over a cycle that did not exist.
              // Nothing of the real page is drawn under the shape: the card
              // and the tiles used to be drawn below the grey blocks, so the
              // blue card sat in the middle of the screen while the skeleton
              // was still sweeping above it.
              if (d.accounts.isNotEmpty && !pending) ...<Widget>[
                MonthBar(
                  label: periodLabel(d.month, d.settings.monthStart, ar: ar),
                  onPrev: () => store.shiftMonth(-1),
                  onNext: () => store.shiftMonth(1),
                ),
                const SizedBox(height: 14),
              ],
              // The hero carries its own side margin (HeroCard's margin is
              // Space.page), so it must not be wrapped in another one: the two added
              // up to a card 36 points in from each edge while every other card on
              // every screen sits at 18.
              if (d.accounts.isNotEmpty && !pending)
                HeroCard(
                  key: const Key('home-hero'),
                  // The hero is what he has, and what a day of the rest of the cycle can
                  // spend, the way the old card read it. The bad news - how far over the
                  // cycle is - sits below in small warning text, not in the big number:
                  // a large negative under "left over" told him nothing he could act on.
                  // In another month the figure is still today's balance, so the card
                  // says so instead of implying it belongs to the month on screen.
                  label: onCurrentCycle ? t.balance : t.currentBalance,
                  value: formatMoney(d.totalBalance),
                  valueNumber: d.totalBalance,
                  // The code of the currency the figure is in, not the one chosen for
                  // display: choosing USD does not turn his EGP into dollars or into
                  // zero. A second currency is named on the line below.
                  currency: currencyLabel(d.moneyCurrency, ar),
                  // Says which money it is: what this cycle has left, a day at a time -
                  // and when the cycle has nothing left, it says only how many days are
                  // left rather than printing a negative daily figure.
                  contextLine: <String>[
                    if (periodLeft <= 0)
                      t.daysLeftOnly(daysLeft)
                    else
                      t.daysLeftCycle(
                        '${formatMoney(perDayLeft.roundToDouble())} ${currencyLabel(d.moneyCurrency, ar)}',
                        daysLeft,
                      ),
                    // Another currency is named on its own, with its own figure: the
                    // two are never added, because there is no rate here to add them
                    // with.
                    for (final MapEntry<String, double> o
                        in d.otherMoneyCurrencies)
                      '${currencyLabel(o.key, ar)} ${formatMoney(o.value)}',
                    // Spending in another currency is never silently left out: a
                    // month with a dollar expense in it is not a month with nothing
                    // spent, and the words say so on the line that already carries
                    // the other currencies.
                    for (final MapEntry<String, double> o
                        in d.otherCurrencySpend)
                      t.plusSpent(
                        '${formatMoney(o.value)} ${currencyWord(o.key, ar)}',
                      ),
                  ].join(' · '),
                  progressLabel: t.dayOfCycle(
                    math.min(d.daysElapsed, periodDays),
                    periodDays,
                  ),
                  progress: periodDays <= 0 ? 0 : d.daysElapsed / periodDays,
                  // The warning is about the period it sits on, not about the balance
                  // the card shows: spending out of money he already had is not an
                  // overrun. It speaks only when this period's spending is past this
                  // period's income, and it names that difference.
                  // The line speaks only when there is something real to compare
                  // against: income recorded in the period, or a budget set. Spending
                  // money is not a failure, and a man who has just started has no
                  // income to be over.
                  warningLine: d.overrunSpeaks
                      ? (d.income <= 0
                            // Nothing recorded as income is not a share of zero.
                            ? t.overNoIncome(
                                '${formatMoney(d.spent - d.income)} ${currencyLabel(d.moneyCurrency, ar)}',
                              )
                            : '${t.overBy} ${formatMoney(d.spent - d.income)} ${t.ofIncome('${formatMoney(d.income)} ${currencyLabel(d.moneyCurrency, ar)}')}')
                      : null,
                  cells: <MapEntry<String, String>>[
                    MapEntry<String, String>(t.income, formatMoney(d.income)),
                    MapEntry<String, String>(t.spent, formatMoney(d.spent)),
                  ],
                  negative: false,
                ),
              const SizedBox(height: 4),
              if (!pending)
                _Actions(
                  key: const Key('home-actions'),
                  labels: <String>[
                    t.expense,
                    t.incomeOne,
                    t.transfer,
                    t.budgets,
                  ],
                  onTaps: quickTaps,
                  icons: <IconData>[
                    Icons.north_east_rounded,
                    Icons.south_west_rounded,
                    Icons.swap_horiz_rounded,
                    Icons.data_usage_rounded,
                  ],
                  // The four actions carry their words in their own colour on a 10%
                  // wash of it. In the light theme the mint and the sky-blue read at
                  // 2.9 and 2.5 to 1 - under the 4.5 floor - so the light theme uses
                  // deeper versions of the same hues: 5.6 and 5.3 to 1, and the violet
                  // goes to 6.0. The dark theme keeps the bright ones, which are
                  // already well clear.
                  hues: <Color>[
                    kAccent,
                    p.bright ? kActionIncomeLight : p.pos,
                    p.bright ? kActionTransferLight : const Color(0xFF7B5CF0),
                    p.bright ? kActionBudgetLight : const Color(0xFF3FA9C9),
                  ],
                ),
              if (d.accounts.isNotEmpty && !pending)
                CanvasSection(
                  key: const Key('home-went'),
                  label: t.whereItWent,
                  trailing: t.activity,
                  onTrailing: onOpenActivity,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      if (ring.isEmpty && d.spentByCurrency.isEmpty)
                        FadeIn(
                          child: Text(
                            t.noSpendingYet,
                            style: MoneyText.base(
                              p,
                              size: 12.5,
                              color: p.ink3,
                              height: 1.4,
                              tracking: 0,
                            ),
                          ),
                        )
                      else ...<Widget>[
                        // The bar takes the full width of its card. It used to stop
                        // 78 points short - the width it reserved for the floating
                        // button, which no longer sits in this band - so the track
                        // ended before every row above and below it and read as
                        // squeezed. Nothing is behind the button here now: the shell
                        // keeps its own band clear.
                        CategoryBar(
                          key: const ValueKey<String>('where-track'),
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
                            name:
                                d.categoryOf(ring[i].key)?.name(ar) ??
                                t.otherLabel,
                            value: ring[i].value,
                            share: ringTotal <= 0
                                ? 0
                                : ring[i].value / ringTotal,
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
              if (!pending &&
                  (vsDelta != null ||
                      savingsRate != null ||
                      d.budgetTotal > 0 ||
                      d.biggestExpenses().isNotEmpty))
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
                                color: d.budgetSpent > d.budgetTotal
                                    ? p.neg
                                    : null,
                                sub:
                                    '${currencyLabel(d.moneyCurrency, ar)} · ${t.insightDaysLeft(d.daysLeft)}',
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 46,
                              color: p.ring,
                              margin: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                            ),
                          ],
                          if (vsDelta != null) ...<Widget>[
                            Expanded(
                              child: _Insight(
                                label: t.vsLast,
                                value:
                                    '${vsDelta > 0 ? '+' : ''}${formatCount(vsDelta)}%',
                                color: vsDelta > 0 ? p.neg : p.pos,
                                sub:
                                    '${t.lastMonthNote} ${formatMoney(lastSame)}',
                              ),
                            ),
                            if (savingsRate != null)
                              Container(
                                width: 1,
                                height: 46,
                                color: p.ring,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                              ),
                          ],
                          if (savingsRate != null)
                            Expanded(
                              child: _Insight(
                                label: t.anSavings,
                                value: '${formatCount(savingsRate)}%',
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
                                          : (d
                                                    .categoryOf(e.categoryId)
                                                    ?.name(ar) ??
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
              if (onCurrentCycle && !pending)
                CanvasSection(
                  label: t.comingUp,
                  trailing: t.bills,
                  onTrailing: () => onSelectTab(3),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      DayStrip(
                        key: const ValueKey<String>('bills-day-strip'),
                        days: strip,
                        dueDays: dueDays,
                        today: todayKey,
                        ar: ar,
                      ),
                      if (upcoming.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: FadeIn(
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
              if (!pending)
                CanvasSection(
                  label: t.budgetTitle,
                  child: Column(
                    children: <Widget>[
                      for (int i = 0; i < budgetRows.length; i++)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  Expanded(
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
                                  const SizedBox(width: 10),
                                  // The share closes the row on the same right edge as
                                  // the track under it.
                                  Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: Text(
                                      key: ValueKey<String>('budget-share-$i'),
                                      '${formatCount((budgetRows[i].value * 100).round())}%',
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
                                ],
                              ),
                              const SizedBox(height: 7),
                              // Full width of the row: the track used to stop at the
                              // share column, 44 points short of every other edge.
                              Bar(
                                key: ValueKey<String>('budget-track-$i'),
                                value: budgetRows[i].value,
                                height: 4,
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
              if (d.balanceAccounts.isNotEmpty && !pending)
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
                    bankOf: store.bankIdOfAccount,
                    dark: !store.lightTheme,
                  ),
                ),
              // Goals last: it is the least time-sensitive block on the screen and
              // it was taking the slot right under the hero.
              if (d.goals.isNotEmpty && !pending)
                CanvasSection(
                  label: t.goal,
                  child: _GoalBlock(
                    name: d.goals.first.name,
                    saved: d.goals.first.saved,
                    target: d.goals.first.target,
                    currency: currencyLabel(d.moneyCurrency, ar),
                    ofLabel: t.ofLabel,
                  ),
                ),
            ]),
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
    super.key,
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
                '${formatCount((pct * 100).round())}%',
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
                '${formatMoney(saved)} $currency',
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

/// A bank's colour is its logo's colour, read from the picture the app ships
/// (`tools/bank_tints.py`). Cash is green. Two things are done to it here and
/// nowhere else:
///
/// - Dark theme lifts the lightness, so a navy or a dark green logo does not
///   disappear into the background. The hue stays the bank's own, so it is the
///   same account in both themes.
/// - Two logos whose colours land too close to tell apart on a ring are
///   separated by hue, and the pair is named here so the change is visible
///   rather than silent: HSBC and Vodafone Cash both read red.
Color accountTint(String bankId, int index, {required bool dark}) {
  Color base;
  if (bankId.isEmpty) {
    // Cash is a deep green, the one he asked for by name. It is kept deep in
    // dark theme too - the lift below would otherwise turn it back into the
    // bright green he rejected - but never so deep that the slice reads as a
    // hole in the ring.
    base = const Color(0xFF1B7A4B);
  } else {
    final int? tint = kBankTints[bankId];
    base = tint == null
        ? kCategoryPalette[index % kCategoryPalette.length]
        : Color(tint);
    // Three pairs read as one colour on a ring. In each, the account that keeps
    // its own colour is the one that holds money or the one he named, and the
    // other moves:
    // - HSBC and Vodafone Cash are both red: Vodafone Cash moves to orange-red.
    // - Cash and National Bank of Egypt are both green: Cash is the one he asked
    //   for by name, so NBE moves to teal.
    // - QNB and CIB are both blue, and he looked at them and kept them: QNB
    //   navy, CIB light blue. Nothing moves there.
    if (bankId == 'vodafonecash') {
      base = const Color(0xFFE06010);
    } else if (bankId == 'nbe') {
      base = const Color(0xFF12A08C);
    }
  }
  final HSVColor hsv = HSVColor.fromColor(base);
  if (dark) {
    // A deep colour is lifted only as far as it needs to be to read against the
    // dark canvas: enough to be a slice, not so much that it becomes a
    // different colour from the one he chose.
    final bool cash = bankId.isEmpty;
    final double floor = cash ? 0.52 : 0.78;
    return hsv
        .withValue(hsv.value < floor ? floor : hsv.value)
        .withSaturation(hsv.saturation < 0.45 ? 0.55 : hsv.saturation)
        .toColor();
  }
  return hsv.withValue(hsv.value > 0.72 ? 0.72 : hsv.value).toColor();
}

/// The accounts block: one donut, one list, and nothing printed twice.
///
/// The total lives in the hole of the donut, so there is no separate figure
/// above it; each account appears once, with its colour, its amount and its
/// share on one line; and pressing a slice names that account in the middle
/// while its row goes bold. An account holding nothing keeps its row, muted,
/// and never takes a slice.
class _BalancesBlock extends StatefulWidget {
  const _BalancesBlock({
    required this.d,
    required this.p,
    required this.t,
    required this.ar,
    required this.onOpen,
    required this.bankOf,
    required this.dark,
  });

  final MoneyData d;
  final Palette p;
  final MoneyStrings t;
  final bool ar;
  final VoidCallback onOpen;
  final String Function(String accountId) bankOf;
  final bool dark;

  @override
  State<_BalancesBlock> createState() => _BalancesBlockState();
}

class _BalancesBlockState extends State<_BalancesBlock>
    with SingleTickerProviderStateMixin {
  late final AnimationController _draw = AnimationController(
    vsync: this,
    duration: kCount,
  )..forward();

  int? _selected;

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
    final double outer = size.width / 2;
    final double inner = outer * 0.62;
    if (d.distance > outer || d.distance < inner) {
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
    // One currency, one total. The donut used to sum every balance as a raw
    // number and dress the result in the display currency, so a 100 USD account
    // became 100 pounds and the ring printed a different total from the hero
    // directly above it. A total is always per currency, because there is no
    // rate here to make it anything else; the other currencies are named on the
    // hero's own line, each with its own figure.
    final List<Account> accounts = d.balanceAccounts
        .where((Account a) => d.currencyOfAccount(a.id) == d.moneyCurrency)
        .toList();
    final Map<String, double> money = <String, double>{
      for (final Account a in accounts)
        if (d.balanceOfAccount(a) != null) a.id: d.balanceOfAccount(a)!,
    };
    // The hero's own number, so the two cannot disagree.
    final double total = d.totalBalance;
    // Largest balance first, an account holding nothing at the bottom, and the
    // ring follows the same order so the donut and the list read the same way
    // round.
    final List<Account> ordered = List<Account>.from(accounts)
      ..sort((Account a, Account b) {
        final double ba = money[a.id] ?? 0;
        final double bb = money[b.id] ?? 0;
        if (ba != bb) return bb.compareTo(ba);
        return accounts.indexOf(a).compareTo(accounts.indexOf(b));
      });
    final List<Account> holding = ordered
        .where((Account a) => (money[a.id] ?? 0) > 0)
        .toList();
    final Map<String, Color> tint = <String, Color>{
      for (int i = 0; i < accounts.length; i++)
        accounts[i].id: accountTint(
          widget.bankOf(accounts[i].id),
          i,
          dark: widget.dark,
        ),
    };
    final Account? chosen = _selected != null && _selected! < holding.length
        ? holding[_selected!]
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Center(
          child: SizedBox(
            width: 148,
            height: 148,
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
                      painter: _DonutPainter(
                        values: <double>[
                          for (final Account a in holding) money[a.id]!,
                        ],
                        colors: <Color>[
                          for (final Account a in holding) tint[a.id]!,
                        ],
                        track: p.track,
                        progress: Curves.easeOutCubic.transform(_draw.value),
                        selected: _selected,
                        holeFactor: 0.62,
                      ),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            if (chosen != null) ...<Widget>[
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  chosen.name,
                                  style: MoneyText.base(
                                    p,
                                    size: 10,
                                    w: FontWeight.w600,
                                    color: p.ink3,
                                    height: 1.1,
                                    tracking: 0,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 2),
                            ],
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Directionality(
                                textDirection: TextDirection.ltr,
                                child: Text(
                                  formatMoney(
                                    chosen == null
                                        ? total
                                        : (money[chosen.id] ?? 0),
                                  ),
                                  style: MoneyText.base(
                                    p,
                                    size: chosen == null ? 19 : 17,
                                    w: FontWeight.w700,
                                    height: 1.05,
                                    tracking: -0.02,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              chosen == null
                                  ? currencyLabel(
                                      widget.d.moneyCurrency,
                                      widget.ar,
                                    )
                                  : '${currencyLabel(widget.d.moneyCurrency, widget.ar)} · ${formatCount(total > 0 ? ((money[chosen.id]! / total) * 100).round() : 0)}%',
                              style: MoneyText.base(
                                p,
                                size: 9.5,
                                w: FontWeight.w600,
                                color: p.ink3,
                                height: 1.1,
                                tracking: 0,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 22),
        for (int i = 0; i < ordered.length; i++)
          _row(
            p,
            t,
            d,
            ordered[i],
            tint,
            money,
            total,
            holding.indexOf(ordered[i]),
          ),
      ],
    );
  }

  Widget _row(
    Palette p,
    MoneyStrings t,
    MoneyData d,
    Account a,
    Map<String, Color> tint,
    Map<String, double> money,
    double total,
    int sliceIndex,
  ) {
    final double? balance = d.balanceOfAccount(a);
    final bool empty = (balance ?? 0) == 0;
    final bool on = sliceIndex >= 0 && _selected == sliceIndex;
    return GestureDetector(
      onTap: widget.onOpen,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: <Widget>[
            Container(
              width: 11,
              height: 11,
              decoration: BoxDecoration(
                color: tint[a.id],
                borderRadius: BorderRadius.circular(4),
                border: on ? Border.all(color: p.ink, width: 1.6) : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                a.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: MoneyText.base(
                  p,
                  size: 13,
                  w: on ? FontWeight.w700 : FontWeight.w500,
                  color: empty ? p.ink3 : p.ink,
                  height: 1.2,
                  tracking: -0.01,
                ),
              ),
            ),
            if (!empty) ...<Widget>[
              Text(
                formatMoney(balance!),
                style: MoneyText.base(
                  p,
                  size: 13,
                  w: FontWeight.w600,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 34,
                child: Text(
                  total > 0
                      ? '${formatCount(((money[a.id]! / total) * 100).round())}%'
                      : '',
                  textAlign: TextAlign.right,
                  style: MoneyText.base(
                    p,
                    size: 11.5,
                    w: FontWeight.w500,
                    color: p.ink3,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
              ),
            ] else
              // An empty account reads 0, in the same place and the same style
              // as every other amount. It still takes no slice: the ring is
              // shares of money that exists.
              Text(
                '0',
                style: MoneyText.base(
                  p,
                  size: 13,
                  w: FontWeight.w600,
                  color: p.ink3,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// One donut: a colour per account, a gap between slices so two neighbours
/// never read as one, the chosen slice drawn thicker, and the whole ring drawn
/// by [progress] so it arrives rather than appearing.
class _DonutPainter extends CustomPainter {
  const _DonutPainter({
    required this.values,
    required this.colors,
    required this.track,
    required this.progress,
    required this.selected,
    required this.holeFactor,
  });
  final List<double> values;
  final List<Color> colors;
  final Color track;
  final double progress;
  final int? selected;
  final double holeFactor;

  @override
  void paint(Canvas canvas, Size size) {
    final double total = values.fold<double>(0, (double a, double b) => a + b);
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double outer = size.width / 2;
    final double width = outer * (1 - holeFactor);
    final double radius = outer - width / 2;
    final Paint base = Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    canvas.drawCircle(center, radius, base);
    if (total <= 0 || progress <= 0) return;
    double start = -math.pi / 2;
    const double gap = 0.035;
    for (int i = 0; i < values.length; i++) {
      final double sweep = (values[i] / total) * 2 * math.pi * progress;
      if (sweep <= 0) continue;
      final bool on = selected == i;
      final Paint slice = Paint()
        ..color = colors[i % colors.length]
        ..style = PaintingStyle.stroke
        ..strokeWidth = on ? width + 5 : width
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start + gap / 2,
        (sweep - gap).clamp(0.0, 2 * math.pi),
        false,
        slice,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.progress != progress ||
      old.selected != selected ||
      old.values != values ||
      old.colors != colors ||
      old.track != track;
}
