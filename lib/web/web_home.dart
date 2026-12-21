import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/period.dart';
import '../data/format.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../design/account_state.dart';
import '../design/components.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';
import '../screens/entry_page.dart';
import '../screens/home_screen_b.dart'
    show
        heroSpendLine,
        kActionBudgetLight,
        kActionIncomeLight,
        kActionTransferLight;
import 'web_frame.dart';

/// Home, laid out for a window: the balance card and the four ways in at the
/// top, the three questions he actually asks side by side under them, and one
/// strip of accounts at the end with a total for each currency.
class WebHome extends StatelessWidget {
  const WebHome({
    super.key,
    required this.store,
    required this.onOpenActivity,
    required this.onOpenBills,
    required this.onOpenBudgets,
    required this.onOpenAccounts,
    required this.onSelectTab,
  });

  final MoneyStore store;
  final VoidCallback onOpenActivity;
  final VoidCallback onOpenBills;
  final VoidCallback onOpenBudgets;
  final VoidCallback onOpenAccounts;
  final ValueChanged<int> onSelectTab;

  @override
  Widget build(BuildContext context) {
    final MoneyData d = store.data;
    final Palette p = MoneyScope.of(context).palette;
    final MoneyStrings t = MoneyScope.of(context).strings;
    final bool ar = t.ar;
    final bool pending = accountPending(store);
    final bool ready = !pending && d.accounts.isNotEmpty;

    final DateTime now = DateTime.now();
    final bool onCurrentCycle = d.month == periodKeyOf(now, d.settings.monthStart);
    final int daysLeft = d.daysLeft;

    final List<MapEntry<String, double>> ring = d.ringRows(
      ar: ar,
      otherLabel: t.otherLabel,
      max: 5,
    );
    final Map<String, Color> ringColors = categoryColors(
      ring.map((MapEntry<String, double> e) => e.key),
    );
    final double ringTotal = ring.fold<double>(
      0,
      (double a, MapEntry<String, double> e) => a + e.value,
    );

    final List<MapEntry<Category, double>> budgetRows =
        <MapEntry<Category, double>>[];
    d.budgets.forEach((String id, double limit) {
      final Category? c = d.categoryOf(id);
      if (c == null) return;
      double spent = 0;
      for (final Entry e in d.monthEntries) {
        if (e.categoryId == id && !e.isIncome) spent += e.amount;
      }
      budgetRows.add(MapEntry<Category, double>(c, spent / (limit <= 0 ? 1 : limit)));
    });

    final String todayKey = _ymd(now);
    final List<String> strip = <String>[
      for (int i = 0; i < 14; i++)
        _ymd(DateTime(now.year, now.month, now.day + i)),
    ];
    final List<Bill> upcoming =
        d.bills.where((Bill b) => !b.paused && b.skippedMonth != d.month).where((
          Bill b,
        ) {
          final String due = b.nextDue(todayKey, startDay: d.settings.monthStart);
          if (due.isEmpty) return false;
          return strip.contains(due);
        }).toList()..sort(
          (Bill a, Bill b) => a
              .nextDue(todayKey, startDay: d.settings.monthStart)
              .compareTo(b.nextDue(todayKey, startDay: d.settings.monthStart)),
        );

    final ({String? line, bool over}) spendLine = heroSpendLine(
      balance: d.totalBalance,
      daysLeft: daysLeft,
      currencyCode: d.moneyCurrency,
      ar: ar,
      t: t,
    );

    final Widget hero = HeroCard(
      // The eye lives on the card that carries the figures, in the corner
      // opposite the label - the top right in English, the top left in Arabic.
      corner: const PrivacyButton(onGradient: true),
      label: onCurrentCycle ? t.balance : t.currentBalance,
      value: formatMoney(d.totalBalance),
      valueNumber: d.totalBalance,
      currency: currencyLabel(d.moneyCurrency, ar),
      contextLine: <String>[
        t.daysLeftOnly(daysLeft),
        for (final MapEntry<String, double> o in d.otherMoneyCurrencies)
          '${currencyLabel(o.key, ar)} ${formatMoney(o.value)}',
        for (final MapEntry<String, double> o in d.otherCurrencySpend)
          t.plusSpent('${formatMoney(o.value)} ${currencyWord(o.key, ar)}'),
      ].join(' · '),
      progressLabel: t.dayOfCycle(
        math.min(d.daysElapsed, d.daysInPeriod),
        d.daysInPeriod,
      ),
      progress: d.daysInPeriod <= 0 ? 0 : d.daysElapsed / d.daysInPeriod,
      warningLine: spendLine.line,
      warningColor: spendLine.over ? null : Colors.white.withValues(alpha: 0.92),
      cells: <MapEntry<String, String>>[
        MapEntry<String, String>(t.income, formatMoney(d.income)),
        MapEntry<String, String>(t.spent, formatMoney(d.spent)),
      ],
      negative: false,
    );

    final Widget quickAdd = WebCard(
      title: t.addTitle,
      child: _QuickGrid(
        onTap: (int i) {
          const List<String> kinds = <String>['out', 'in', 'xfer', 'budget'];
          if (i == 3) {
            onSelectTab(4);
            return;
          }
          showEntryPage(context, store: store, type: kinds[i]);
        },
      ),
    );

    final Widget went = WebCard(
      title: t.whereItWent,
      link: t.activity,
      onLink: onOpenActivity,
      child: ring.isEmpty
          ? WebNote(t.noSpendingYet)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                CategoryBar(
                  values: ring
                      .map((MapEntry<String, double> e) => e.value)
                      .toList(),
                  total: ringTotal,
                  colors: <Color>[
                    for (final MapEntry<String, double> e in ring) ringColors[e.key]!,
                  ],
                ),
                const SizedBox(height: 10),
                for (int i = 0; i < ring.length; i++)
                  CategoryShareRow(
                    name: d.categoryOf(ring[i].key)?.name(ar) ?? t.otherLabel,
                    value: ring[i].value,
                    share: ringTotal <= 0 ? 0 : ring[i].value / ringTotal,
                    color: ringColors[ring[i].key]!,
                    icon: categoryIcon(
                      d.categoryOf(ring[i].key)?.icon ?? ring[i].key,
                      categoryId: ring[i].key,
                    ),
                    showTop: i > 0,
                  ),
              ],
            ),
    );

    final Widget coming = WebCard(
      title: t.comingUp,
      link: t.bills,
      onLink: onOpenBills,
      child: !onCurrentCycle
          ? WebNote(t.nothingDue)
          : (upcoming.isEmpty
                ? WebNote(t.nothingDue)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (int i = 0; i < math.min(3, upcoming.length); i++)
                        _BillRow(
                          bill: upcoming[i],
                          due: upcoming[i].nextDue(
                            todayKey,
                            startDay: d.settings.monthStart,
                          ),
                          d: d,
                          ar: ar,
                          p: p,
                          t: t,
                          showTop: i > 0,
                        ),
                    ],
                  )),
    );

    final Widget budgets = WebCard(
      title: t.budgets,
      link: t.all,
      onLink: onOpenBudgets,
      child: budgetRows.isEmpty
          ? WebNote(t.budgetsEmpty)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (int i = 0; i < budgetRows.length; i++)
                  _BudgetLine(
                    cat: budgetRows[i].key,
                    share: budgetRows[i].value,
                    limit: d.budgets[budgetRows[i].key.id] ?? 0,
                    spent: _spentOn(d, budgetRows[i].key.id),
                    color: categoryColor(budgetRows[i].key.id),
                    p: p,
                    t: t,
                    ar: ar,
                    showTop: i > 0,
                  ),
              ],
            ),
    );

    final Widget accounts = _AccountsStrip(
      store: store,
      onOpen: onOpenAccounts,
    );

    return WebPage(
      monthLabel: ready ? periodLabel(d.month, d.settings.monthStart, ar: ar) : '',
      onPrev: () => store.shiftMonth(-1),
      onNext: () => store.shiftMonth(1),
      title: t.home,
      subtitle: store.usingDemoData ? t.demoNote : null,
      // The eye is on the balance card here, not in the header.
      showPrivacy: false,
      children: <Widget>[
        if (pending)
          WebCard(title: t.balance, child: WebNote(t.loading))
        else if (!ready)
          WebCard(
            title: t.noAccountsTitle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                WebNote(t.noAccountsBody),
                const SizedBox(height: 14),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: _AccentButton(
                    label: t.addAccount,
                    onTap: onOpenAccounts,
                  ),
                ),
              ],
            ),
          )
        else ...<Widget>[
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints c) {
              final bool grid = c.maxWidth >= kWebGridSwitch;
              if (!grid) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    hero,
                    const SizedBox(height: 16),
                    quickAdd,
                    const SizedBox(height: 16),
                    went,
                    const SizedBox(height: 16),
                    coming,
                    const SizedBox(height: 16),
                    budgets,
                    const SizedBox(height: 16),
                    accounts,
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(flex: 5, child: hero),
                      const SizedBox(width: 16),
                      Expanded(flex: 2, child: quickAdd),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(child: went),
                      const SizedBox(width: 16),
                      Expanded(child: coming),
                      const SizedBox(width: 16),
                      Expanded(child: budgets),
                    ],
                  ),
                  const SizedBox(height: 16),
                  accounts,
                ],
              );
            },
          ),
        ],
      ],
    );
  }

  static String _ymd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static double _spentOn(MoneyData d, String categoryId) {
    double spent = 0;
    for (final Entry e in d.monthEntries) {
      if (e.categoryId == categoryId && !e.isIncome) spent += e.amount;
    }
    return spent;
  }
}

class _QuickGrid extends StatelessWidget {
  const _QuickGrid({required this.onTap});

  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    final MoneyStrings t = MoneyScope.of(context).strings;
    final List<String> labels = <String>[
      t.expense,
      t.incomeOne,
      t.transfer,
      t.budgets,
    ];
    final List<IconData> icons = <IconData>[
      Icons.north_east_rounded,
      Icons.south_west_rounded,
      Icons.swap_horiz_rounded,
      Icons.data_usage_rounded,
    ];
    final List<Color> hues = <Color>[
      kAccent,
      p.bright ? kActionIncomeLight : p.pos,
      p.bright ? kActionTransferLight : const Color(0xFF7B5CF0),
      p.bright ? kActionBudgetLight : const Color(0xFF3FA9C9),
    ];
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        // Two across when the card is a phone's width, one column when the card
        // is a sliver beside the hero on a very wide screen.
        final int cols = c.maxWidth < 190 ? 1 : 2;
        final double w = (c.maxWidth - (cols - 1) * 10) / cols;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: <Widget>[
            for (int i = 0; i < 4; i++)
              SizedBox(
                width: w,
                child: _QuickTile(
                  label: labels[i],
                  icon: icons[i],
                  hue: hues[i],
                  primary: i == 0,
                  onTap: () => onTap(i),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _QuickTile extends StatefulWidget {
  const _QuickTile({
    required this.label,
    required this.icon,
    required this.hue,
    required this.primary,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color hue;
  final bool primary;
  final VoidCallback onTap;

  @override
  State<_QuickTile> createState() => _QuickTileState();
}

class _QuickTileState extends State<_QuickTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    final Color fg = widget.primary ? Colors.white : widget.hue;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 58,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: widget.primary
                ? widget.hue
                : (_hover ? p.surface2 : p.surface),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: widget.primary ? Colors.transparent : p.rim,
            ),
          ),
          child: Row(
            children: <Widget>[
              Icon(widget.icon, size: 18, color: fg),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MoneyText.base(
                    p,
                    size: 12.5,
                    w: FontWeight.w600,
                    color: widget.primary ? Colors.white : p.ink2,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BillRow extends StatelessWidget {
  const _BillRow({
    required this.bill,
    required this.due,
    required this.d,
    required this.ar,
    required this.p,
    required this.t,
    this.showTop = true,
  });

  final Bill bill;
  final String due;
  final MoneyData d;
  final bool ar;
  final Palette p;
  final MoneyStrings t;
  final bool showTop;

  @override
  Widget build(BuildContext context) {
    final String monthName = monthLabel(due.substring(0, 7), ar: ar);
    final String chip = ar
        ? monthName
        : monthName.substring(0, math.min(3, monthName.length));
    final String account = d.accountOf(bill.accountId)?.name ?? '';
    final Category? cat = d.categoryOf(bill.categoryId);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: showTop ? Border(top: BorderSide(color: p.rim)) : null,
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: p.surface2,
              borderRadius: BorderRadius.circular(11),
            ),
            alignment: Alignment.center,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Text(
                  localizeDigits('${int.parse(due.substring(8, 10))}'),
                  style: MoneyText.base(
                    p,
                    size: 12,
                    w: FontWeight.w700,
                    height: 1,
                    tracking: 0,
                  ),
                ),
                const SizedBox(height: 2),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      chip,
                      maxLines: 1,
                      style: MoneyText.base(
                        p,
                        size: 8.5,
                        w: FontWeight.w600,
                        color: p.ink3,
                        height: 1,
                        tracking: 0,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  bill.name,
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
                const SizedBox(height: 2),
                Text(
                  <String>[
                    if (account.isNotEmpty) account,
                    if (cat != null) cat.name(ar),
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MoneyText.base(
                    p,
                    size: 10.5,
                    color: p.ink3,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatMoney(bill.amount),
            style: MoneyText.base(
              p,
              size: 13,
              w: FontWeight.w600,
              height: 1.2,
              tracking: 0,
            ),
          ),
        ],
      ),
    );
  }
}

class _BudgetLine extends StatelessWidget {
  const _BudgetLine({
    required this.cat,
    required this.share,
    required this.limit,
    required this.spent,
    required this.color,
    required this.p,
    required this.t,
    required this.ar,
    this.showTop = true,
  });

  final Category cat;
  final double share;
  final double limit;
  final double spent;
  final Color color;
  final Palette p;
  final MoneyStrings t;
  final bool ar;
  final bool showTop;

  @override
  Widget build(BuildContext context) {
    final bool over = spent > limit;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(
        border: showTop ? Border(top: BorderSide(color: p.rim)) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  cat.name(ar),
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
              Text(
                ar
                    ? '${formatMoney(spent)} من ${formatMoney(limit)}'
                    : '${formatMoney(spent)} of ${formatMoney(limit)}',
                style: MoneyText.base(
                  p,
                  size: 11.5,
                  color: p.ink3,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Bar(
            value: share.isFinite ? share : 0,
            height: 6,
            fill: over ? p.neg : color,
          ),
        ],
      ),
    );
  }
}

class _AccountsStrip extends StatelessWidget {
  const _AccountsStrip({required this.store, required this.onOpen});

  final MoneyStore store;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final MoneyData d = store.data;
    final Palette p = MoneyScope.of(context).palette;
    final MoneyStrings t = MoneyScope.of(context).strings;
    final bool ar = t.ar;

    final List<Account> accounts = List<Account>.from(d.balanceAccounts)
      ..sort((Account a, Account b) {
        final double ba = d.balanceOfAccount(a) ?? 0;
        final double bb = d.balanceOfAccount(b) ?? 0;
        return bb.compareTo(ba);
      });

    final List<MapEntry<String, double>> totals =
        d.balanceByCurrency.entries.where((MapEntry<String, double> e) => e.value != 0).toList()
          ..sort((MapEntry<String, double> a, MapEntry<String, double> b) {
            if (a.key == d.moneyCurrency) return -1;
            if (b.key == d.moneyCurrency) return 1;
            return a.key.compareTo(b.key);
          });

    return WebPanel(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints c) {
          final bool row = c.maxWidth >= 760;
          final List<Widget> items = <Widget>[
            for (final Account a in accounts)
              _AccountCell(
                account: a,
                amount: d.balanceOfAccount(a),
                currency: d.currencyOfAccount(a.id),
                p: p,
                ar: ar,
                t: t,
              ),
          ];
          final Widget totalsBlock = _CurrencyTotals(
            totals: totals,
            p: p,
            ar: ar,
          );
          if (!row) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final Widget w in items) ...<Widget>[
                  w,
                  const Divider(height: 18, color: Colors.transparent),
                ],
                const Divider(height: 1),
                const SizedBox(height: 12),
                totalsBlock,
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              for (int i = 0; i < items.length; i++) ...<Widget>[
                if (i > 0) _Sep(p: p),
                Flexible(child: items[i]),
              ],
              _Sep(p: p),
              totalsBlock,
            ],
          );
        },
      ),
    );
  }
}

class _Sep extends StatelessWidget {
  const _Sep({required this.p});
  final Palette p;

  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    height: 34,
    margin: const EdgeInsets.symmetric(horizontal: 14),
    color: p.rim,
  );
}

class _AccountCell extends StatelessWidget {
  const _AccountCell({
    required this.account,
    required this.amount,
    required this.currency,
    required this.p,
    required this.ar,
    required this.t,
  });

  final Account account;
  final double? amount;
  final String currency;
  final Palette p;
  final bool ar;
  final MoneyStrings t;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: p.surface2,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            account.name.isEmpty ? '·' : account.name.substring(0, 1).toUpperCase(),
            style: MoneyText.base(
              p,
              size: 12,
              w: FontWeight.w700,
              height: 1,
              tracking: 0,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                account.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: MoneyText.base(
                  p,
                  size: 12.5,
                  w: FontWeight.w600,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _accountKindLabel(t, account.kind),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: MoneyText.base(
                  p,
                  size: 10.5,
                  color: p.ink3,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text.rich(
          TextSpan(
            children: <InlineSpan>[
              TextSpan(text: amount == null ? '—' : formatMoney(amount!)),
              TextSpan(
                text: ' ${currencyLabel(currency, ar)}',
                style: MoneyText.base(
                  p,
                  size: 10.5,
                  w: FontWeight.w600,
                  color: p.ink3,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
            ],
          ),
          style: MoneyText.base(
            p,
            size: 13,
            w: FontWeight.w600,
            height: 1.2,
            tracking: 0,
          ),
        ),
      ],
    );
  }
}

/// One total per currency, each labelled with its own code. There is never one
/// total across currencies: there is no rate here to add them with.
class _CurrencyTotals extends StatelessWidget {
  const _CurrencyTotals({
    required this.totals,
    required this.p,
    required this.ar,
  });

  final List<MapEntry<String, double>> totals;
  final Palette p;
  final bool ar;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < totals.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: 24),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                ar
                    ? 'إجمالي ${currencyLabel(totals[i].key, ar)}'
                    : '${totals[i].key} total',
                style: MoneyText.base(
                  p,
                  size: 10.5,
                  w: FontWeight.w600,
                  color: p.ink3,
                  height: 1.2,
                  tracking: 0.06,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                formatMoney(totals[i].value),
                style: MoneyText.base(
                  p,
                  size: 17,
                  w: FontWeight.w600,
                  height: 1.15,
                  tracking: -0.01,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _AccentButton extends StatelessWidget {
  const _AccentButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: kAccent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: MoneyText.base(
            p,
            size: 12.5,
            w: FontWeight.w600,
            color: Colors.white,
            height: 1.2,
            tracking: 0,
          ),
        ),
      ),
    );
  }
}

String _accountKindLabel(MoneyStrings t, String kind) {
  switch (kind) {
    case 'bank':
      return t.kindBank;
    case 'wallet':
      return t.kindWallet;
    case 'card':
      return t.kindCard;
    default:
      return t.kindCash;
  }
}
