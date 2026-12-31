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
import 'settings_page.dart';
import 'category_manage.dart';
import 'verify_page.dart';
import '../review.dart';

bool _settingsFired = false;
bool _catFired = false;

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
    // What is left to spend a day for the rest of the period. The bare spent-
    // per-day average is gone from this card: it was a number with no question
    // behind it, and he read it as advice.
    final int daysLeft = d.daysLeft;
    // The big number is his balance, across every account, all time, and the
    // line under it is that same balance spread over the days the cycle has
    // left. He asked for exactly this: "what I have now, how far does it take
    // me". An earlier card divided this period's income less its spending
    // instead, and printed "Over by 30.50 of 70 EGP income" under a balance of
    // +113.37 - a contradiction on one card, because it was one.
    final ({String? line, bool over}) spendLine = heroSpendLine(
      balance: d.totalBalance,
      daysLeft: daysLeft,
      currencyCode: d.moneyCurrency,
      ar: ar,
      t: t,
    );
    final int periodDays = periodLength(d.month, d.settings.monthStart);

    final List<MapEntry<String, double>> ring = d.ringRows(
      ar: ar,
      otherLabel: t.otherLabel,
      max: 5,
    );
    // One colour per slice, resolved against the others in this bar: the bar
    // and the rows under it read from this one map.
    final Map<String, Color> ringColors = categoryColors(
      ring.map((MapEntry<String, double> e) => e.key),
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
            final String due = b.nextDue(todayKey, startDay: d.settings.monthStart);
            // A bill outside its own window is not coming up: not before it
            // starts, and not after it ends.
            if (due.isEmpty) return false;
            return strip.contains(due);
          },
        ).toList()..sort(
          (Bill a, Bill b) =>
              a.nextDue(todayKey, startDay: d.settings.monthStart).compareTo(b.nextDue(todayKey, startDay: d.settings.monthStart)),
        );
    final Set<String> dueDays = <String>{
      for (final Bill b in upcoming) b.nextDue(todayKey, startDay: d.settings.monthStart),
    };

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      // The pill floats over this list, and the add button floats above the
      // pill: the last block has to be able to come up clear of both, so the
      // end of the scroll is the button's room, not a band the list stops at.
      padding: EdgeInsets.only(bottom: Space.dockBand + bottomInset(context)),
      children: <Widget>[
        // The phone's rows are sealed and its key cannot open them. The rows are
        // still on the device and nothing was deleted; this says so instead of
        // letting a locked phone look like an account with nothing in it.
        if (store.localLocked) _LockedNote(p: p, t: t),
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
                // The eye is on the balance card on this screen.
                showPrivacy: false,
                // The demo note is on whenever the ledger in front of him is the
                // seed rather than his own: the seed is loaded only by the review
                // hook, so a real account never shows it, and a screen that is
                // showing made-up numbers says so.
                subtitle: store.usingDemoData ? t.demoNote : t.balance,
                actions: <Widget>[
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
                  corner: const PrivacyButton(onGradient: true),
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
                    // The days left, and nothing else: the day's figure has its
                    // own line below, and two different averages on one card is
                    // how the numbers stopped adding up in his head.
                    t.daysLeftOnly(daysLeft),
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
                  // The line under the bar is the balance's own arithmetic: what
                  // a day of the rest of the cycle can carry, or how far past
                  // zero it is. White while there is money, red only when there
                  // is not.
                  warningLine: spendLine.line,
                  warningColor: spendLine.over
                      ? null
                      : Colors.white.withValues(alpha: 0.92),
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
                              ringColors[e.key]!,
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
                            color: ringColors[ring[i].key]!,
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
              // The forecast, and nothing else. A savings rate with no income,
              // a comparison with no last month and a list that mixed a
              // transfer with a taxi fare were three ways of saying nothing;
              // this card answers one question - will the money last to the
              // end of the cycle - and disappears when it cannot answer it.
              if (!pending && onCurrentCycle && d.runway != null)
                CanvasSection(
                  label: t.insights,
                  child: _RunwayCard(
                    runway: d.runway!,
                    p: p,
                    t: t,
                    ar: ar,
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
                            due: upcoming[i].nextDue(todayKey, startDay: d.settings.monthStart),
                            paid: upcoming[i].isPaidFor(
                              upcoming[i].nextDue(todayKey, startDay: d.settings.monthStart).substring(0, 7),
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

/// The forecast: the day the money runs out, the rate it was measured at, and
/// a line from today to the end of the cycle with the run-out day marked.
///
/// One question, one answer. It says nothing the balance card says, and when it
/// has nothing honest to say the card is not drawn at all.
class _RunwayCard extends StatelessWidget {
  const _RunwayCard({
    required this.runway,
    required this.p,
    required this.t,
    required this.ar,
  });

  final Runway runway;
  final Palette p;
  final MoneyStrings t;
  final bool ar;

  String _day(DateTime d) => shortDate(
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
    ar: ar,
  );

  @override
  Widget build(BuildContext context) {
    final bool short = !runway.reachesEnd;
    // A day or two is a warning; more than three is a different sentence in a
    // stronger colour, because a week short is not a nudge.
    final Color tone = short
        ? (runway.daysShort > 3 ? p.neg : p.warn)
        : p.accentText;
    final String head = short
        ? t.insightRunOut(_day(runway.runOut))
        : t.insightLastsUntil(_day(runway.runOut));
    // The card says one thing: when the money runs out. The daily figure is the
    // hero's now - "what you can spend a day" - and a second one here, taken
    // from a different arithmetic (a burn rate against an even spread), put two
    // different "a day" numbers on one screen. A card that says only how long
    // it lasts cannot contradict the number above it.
    final String sub = short
        ? (runway.daysShort > 3
              ? t.insightDaysShort(runway.daysShort)
              : t.insightDaysBeforeEnd(runway.daysShort))
        : '';

    final int total = runway.daysToEnd < 1 ? 1 : runway.daysToEnd;
    final int covered = short
        ? (total - runway.daysShort).clamp(0, total)
        : total;
    final double fraction = covered / total;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          head,
          style: MoneyText.base(
            p,
            size: 27,
            w: FontWeight.w700,
            color: p.ink,
            height: 1.1,
            tracking: -0.02,
          ),
        ),
        if (sub.isNotEmpty) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            sub,
            style: MoneyText.base(
              p,
              size: 13,
              w: FontWeight.w600,
              color: tone,
              height: 1.2,
              tracking: 0,
            ),
          ),
        ],
        const SizedBox(height: 16),
        // The line from today to the end of the cycle. It runs right to left on
        // an Arabic screen like every other bar in the app.
        LayoutBuilder(
          builder: (BuildContext ctx, BoxConstraints c) {
            return SizedBox(
              height: 18,
              child: Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  Align(
                    alignment: Alignment.center,
                    child: Container(
                      height: 6,
                      decoration: BoxDecoration(
                        color: p.track,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FractionallySizedBox(
                      widthFactor: fraction,
                      child: Container(
                        height: 6,
                        decoration: BoxDecoration(
                          color: tone,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                  Align(
                    alignment: AlignmentDirectional(fraction * 2 - 1, 0),
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: p.canvas,
                        shape: BoxShape.circle,
                        border: Border.all(color: tone, width: 2.5),
                      ),
                      child: Center(
                        child: Container(
                          width: 4,
                          height: 4,
                          decoration: BoxDecoration(
                            color: tone,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                _day(DateTime.now()),
                style: MoneyText.base(
                  p,
                  size: 10.5,
                  w: FontWeight.w500,
                  color: p.ink3,
                  height: 1.1,
                  tracking: 0,
                ),
              ),
            ),
            Text(
              _day(
                DateTime(
                  DateTime.now().year,
                  DateTime.now().month,
                  DateTime.now().day + total - 1,
                ),
              ),
              style: MoneyText.base(
                p,
                size: 10.5,
                w: FontWeight.w500,
                color: p.ink3,
                height: 1.1,
                tracking: 0,
              ),
            ),
          ],
        ),

      ],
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
                    // The label scales down inside its chip rather than
                    // truncating: at a 200% font "Expense" came out as
                    // "Expe..." and the row overflowed by 160 px. The chips
                    // are fixed-size controls, so the four of them keep one
                    // row and the type inside gives way, as the hero figures
                    // do - the only two places the app does that.
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          labels[0],
                          maxLines: 1,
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
        ReflowRow(
          alignment: WrapAlignment.start,
          spacing: 5,
          runSpacing: 2,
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
    required this.dark,
  });

  final MoneyData d;
  final Palette p;
  final MoneyStrings t;
  final bool ar;
  final VoidCallback onOpen;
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
          accounts[i].kind == 'cash' ? '' : accounts[i].id,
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
              // The name takes three fifths of the free width and the figures
              // two, so the figures sit at the row's trailing edge instead of
              // stopping a column short of it. Equal shares left a dead gap
              // under the percentages on his phone: the group only needed 97 of
              // the 152 it was given, and the rest of its share stayed empty.
              flex: 3,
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
              // The figure and the share are one group, given the room the name
              // leaves and scaled down to it. At a 200% font the row overflowed
              // by 160 px on Home, and a balance is the one thing on this row
              // that must never be clipped.
              Flexible(
                flex: 2,
                fit: FlexFit.tight,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerEnd,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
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
                    ],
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

/// The line under the hero: the balance spread over the days the cycle has
/// left, or how far past zero it is.
///
/// One figure, from the number the card already shows. The days left are on the
/// line above, so they are not repeated here, and nothing is said at all once
/// the cycle has no days left: there is no average to take, and the balance is
/// already the big number.
({String? line, bool over}) heroSpendLine({
  required double balance,
  required int daysLeft,
  required String currencyCode,
  required bool ar,
  required MoneyStrings t,
}) {
  if (daysLeft <= 0) return (line: null, over: false);
  if (balance > 0) {
    final String amount =
        '${formatMoney(balance / daysLeft)} ${currencyLabel(currencyCode, ar)}';
    return (
      line: daysLeft == 1 ? t.leftForToday(amount) : t.aDayFromBalance(amount),
      over: false,
    );
  }
  final String amount =
      '${formatMoney(balance.abs())} ${currencyLabel(currencyCode, ar)}';
  return (line: t.overBalance(amount), over: true);
}


/// One line, only when it is true: the local copy is sealed and this phone
/// cannot open it. It never says "no data" - the data is there, which is the
/// whole difference.
class _LockedNote extends StatelessWidget {
  const _LockedNote({required this.p, required this.t});

  final Palette p;
  final MoneyStrings t;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: p.surface2,
          borderRadius: BorderRadius.circular(Radii.card),
          border: Border.all(color: p.ring),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(Icons.lock_outline_rounded, size: 16, color: p.ink2),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                t.ledgerLocked,
                style: MoneyText.base(
                  p,
                  size: 11.5,
                  color: p.ink2,
                  height: 1.35,
                  tracking: 0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
