import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/format.dart';
import '../data/models.dart';
import '../data/period.dart';
import '../data/store.dart';
import '../design/account_state.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';
import '../screens/bills_screen.dart';
import 'web_frame.dart';

/// Bills on a window: what is due in the period, what has been paid, and every
/// bill in the window with the date it falls on. Adding, editing and paying all
/// open the phone's own sheets, so a bill is made and paid the same way in both
/// apps.
class WebBills extends StatelessWidget {
  const WebBills({super.key, required this.store});

  final MoneyStore store;

  @override
  Widget build(BuildContext context) {
    final MoneyData d = store.data;
    final Palette p = MoneyScope.of(context).palette;
    final MoneyStrings t = MoneyScope.of(context).strings;
    final bool ar = t.ar;
    final bool pending = accountPending(store);

    final DateTime now = DateTime.now();
    final String today = _ymd(now);
    final List<Bill> bills = d.bills.where((Bill b) => b.activeIn(d.month)).toList()
      ..sort((Bill a, Bill b) => a.day.compareTo(b.day));

    double due = 0;
    double paid = 0;
    for (final Bill b in bills) {
      if (b.paused) continue;
      due += b.amount;
      if (b.isPaidFor(d.month)) paid += b.amount;
    }

    return WebPage(
      monthLabel: periodLabel(d.month, d.settings.monthStart, ar: ar),
      onPrev: () => store.shiftMonth(-1),
      onNext: () => store.shiftMonth(1),
      title: t.bills,
      subtitle: t.billsThisMonth,
      actions: <Widget>[
        _AccentAction(
          label: t.addBill,
          onTap: () => showBillSheet(context, store: store, month: d.month),
        ),
      ],
      children: <Widget>[
        if (pending)
          WebCard(title: t.bills, child: WebNote(t.loading))
        else ...<Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: _Figure(
                  label: t.billsThisMonth,
                  value: formatMoney(due),
                  color: p.ink,
                  p: p,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Figure(
                  label: t.paid,
                  value: formatMoney(paid),
                  color: p.pos,
                  p: p,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Figure(
                  label: t.remainingLabel,
                  value: formatMoney(math.max(0, due - paid)),
                  color: (due - paid) > 0 ? p.warn : p.ink3,
                  p: p,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          WebPanel(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
            child: bills.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: WebNote(t.noBills)),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (int i = 0; i < bills.length; i++)
                        _BillRow(
                          bill: bills[i],
                          store: store,
                          month: d.month,
                          d: d,
                          p: p,
                          t: t,
                          ar: ar,
                          today: today,
                          showTop: i > 0,
                        ),
                    ],
                  ),
          ),
        ],
      ],
    );
  }
}

class _BillRow extends StatelessWidget {
  const _BillRow({
    required this.bill,
    required this.store,
    required this.month,
    required this.d,
    required this.p,
    required this.t,
    required this.ar,
    required this.today,
    required this.showTop,
  });

  final Bill bill;
  final MoneyStore store;
  final String month;
  final MoneyData d;
  final Palette p;
  final MoneyStrings t;
  final bool ar;
  final String today;
  final bool showTop;

  @override
  Widget build(BuildContext context) {
    final bool isPaid = bill.isPaidFor(month);
    final bool onCurrent = month == periodKeyOf(DateTime.now(), d.settings.monthStart);
    final String dueKey = onCurrent
        ? bill.nextDue(today, startDay: d.settings.monthStart)
        : '';
    final bool overdue =
        !isPaid && dueKey.isNotEmpty && dueKey.compareTo(today) < 0;
    final Account? account = d.accountOf(bill.accountId);
    final Category? cat = d.categoryOf(bill.categoryId);
    final String date = _dueDate(d, bill, ar);

    final Widget name = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          bill.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: MoneyText.base(
            p,
            size: 13.5,
            w: FontWeight.w600,
            height: 1.2,
            tracking: 0,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          <String>[
            if (cat != null) cat.name(ar),
            if (account != null) account.name,
            if (bill.paused) t.pausedTag,
          ].join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: MoneyText.base(
            p,
            size: 11,
            color: p.ink3,
            height: 1.2,
            tracking: 0,
          ),
        ),
      ],
    );

    final Widget amount = Text(
      '${formatMoney(bill.amount)} ${currencyLabel(d.currencyOfBill(bill), ar)}',
      textAlign: TextAlign.end,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: MoneyText.base(
        p,
        size: 13,
        w: FontWeight.w600,
        height: 1.2,
        tracking: 0,
      ),
    );

    final Widget chip = _Chip(
      label: isPaid ? t.paid : (overdue ? t.overdue : t.upcoming),
      color: isPaid ? p.pos : (overdue ? p.neg : p.warn),
      p: p,
    );

    final Widget pay = _SmallAction(
      label: isPaid ? t.undoPay : t.payLabel,
      onTap: () async {
        if (isPaid) {
          await store.unpayBill(bill, month);
        } else {
          await showBillPaySheet(
            context,
            store: store,
            bill: bill,
            month: month,
          );
        }
      },
      p: p,
    );

    final Widget edit = _IconAction(
      icon: Icons.edit_rounded,
      label: t.edit,
      onTap: () => showBillSheet(
        context,
        store: store,
        month: month,
        bill: bill,
      ),
      p: p,
    );

    final Widget dateText = Text(
      date,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: MoneyText.base(
        p,
        size: 12,
        color: p.ink3,
        height: 1.2,
        tracking: 0,
      ),
    );

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: showTop ? Border(top: BorderSide(color: p.rim)) : null,
      ),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints bc) {
          if (bc.maxWidth < 700) {
            // A phone's width: name and amount on one line, the date and what
            // can be done with the bill on the next.
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(child: name),
                    const SizedBox(width: 10),
                    Flexible(child: amount),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    chip,
                    const SizedBox(width: 10),
                    Expanded(child: dateText),
                    pay,
                    const SizedBox(width: 8),
                    edit,
                  ],
                ),
              ],
            );
          }
          return Row(
            children: <Widget>[
              Expanded(flex: 3, child: name),
              Expanded(flex: 2, child: dateText),
              SizedBox(width: 110, child: amount),
              const SizedBox(width: 14),
              chip,
              const SizedBox(width: 12),
              pay,
              const SizedBox(width: 8),
              edit,
            ],
          );
        },
      ),
    );
  }
}

/// The day this bill falls on inside the period on screen.
String _dueDate(MoneyData d, Bill b, bool ar) {
  final DateTime first = d.periodStart;
  final int day = b.day.clamp(1, 28);
  final DateTime when = DateTime(first.year, first.month, day);
  return shortDate(
    '${when.year.toString().padLeft(4, '0')}-${when.month.toString().padLeft(2, '0')}-${when.day.toString().padLeft(2, '0')}',
    ar: ar,
  );
}

String _ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.color, required this.p});

  final String label;
  final Color color;
  final Palette p;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: MoneyText.base(
          p,
          size: 10,
          w: FontWeight.w700,
          color: color,
          height: 1.2,
          tracking: 0,
        ),
      ),
    );
  }
}

class _SmallAction extends StatelessWidget {
  const _SmallAction({
    required this.label,
    required this.onTap,
    required this.p,
  });

  final String label;
  final VoidCallback onTap;
  final Palette p;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: p.ring),
        ),
        child: Text(
          label,
          style: MoneyText.base(
            p,
            size: 11.5,
            w: FontWeight.w600,
            color: p.ink2,
            height: 1.2,
            tracking: 0,
          ),
        ),
      ),
    );
  }
}

class _IconAction extends StatelessWidget {
  const _IconAction({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.p,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Palette p;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: p.ring),
          ),
          child: Icon(icon, size: 15, color: p.ink3),
        ),
      ),
    );
  }
}

class _AccentAction extends StatelessWidget {
  const _AccentAction({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 16),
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

class _Figure extends StatelessWidget {
  const _Figure({
    required this.label,
    required this.value,
    required this.color,
    required this.p,
  });

  final String label;
  final String value;
  final Color color;
  final Palette p;

  @override
  Widget build(BuildContext context) {
    return WebPanel(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: MoneyText.base(
              p,
              size: 10.5,
              w: FontWeight.w600,
              color: p.ink3,
              height: 1.2,
              tracking: 0.08,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: MoneyText.base(
              p,
              size: 19,
              w: FontWeight.w600,
              color: color,
              height: 1.15,
              tracking: -0.01,
            ),
          ),
        ],
      ),
    );
  }
}
