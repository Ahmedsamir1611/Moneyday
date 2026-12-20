import 'package:flutter/material.dart';

import '../design/motion.dart';

import 'package:flutter/services.dart';

import '../data/format.dart';
import '../data/ids.dart';
import '../data/models.dart';
import '../data/reminders.dart';
import '../data/store.dart';
import '../design/account_state.dart';
import '../design/components.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../review.dart';

/// Bills and subscriptions, in the approved B language.
///
/// The month is the unit: a bill is paid for a month, skipped for a month, or
/// paused entirely. The hero carries the month's total with the two facts that
/// explain it (how many are paid, what the subscriptions come to), then one
/// plain list sorted by the day it falls due, with add and edit on a sheet.
class BillsScreen extends StatefulWidget {
  const BillsScreen({super.key, required this.store});

  final MoneyStore store;

  @override
  State<BillsScreen> createState() => _BillsScreenState();
}

class _BillsScreenState extends State<BillsScreen> {
  late String _month = widget.store.data.month;

  @override
  void initState() {
    super.initState();
    // A capture URL can ask for the sheet to be open, so the sheet itself can
    // be reviewed without a tap.
    if (reviewSheet.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final MoneyScope scope = MoneyScope.of(context);
        final Bill? editing =
            reviewSheet != 'add' && widget.store.data.bills.isNotEmpty
            ? widget.store.data.bills.first
            : null;
        _openSheet(scope.palette, scope.strings, bill: editing);
      });
    }
  }

  static String _shift(String month, int by) {
    final int y = int.tryParse(month.split('-').first) ?? 2026;
    final int m = int.tryParse(month.split('-').last) ?? 1;
    final DateTime d = DateTime(y, m + by);
    return '${d.year}-${d.month.toString().padLeft(2, '0')}';
  }

  Future<void> _openSheet(Palette p, MoneyStrings t, {Bill? bill}) async {
    await showModalBottomSheet<void>(
      useSafeArea: true,
      context: context,
      isScrollControlled: true,
      sheetAnimationStyle: kSheetStyle,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) => _BillSheet(
        store: widget.store,
        month: _month,
        bill: bill,
        p: p,
        t: t,
        ar: t.ar,
      ),
    );
  }

  Future<void> _openPaySheet(Palette p, MoneyStrings t, Bill bill) async {
    await showModalBottomSheet<void>(
      useSafeArea: true,
      context: context,
      isScrollControlled: true,
      sheetAnimationStyle: kSheetStyle,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) => _PaySheet(
        store: widget.store,
        bill: bill,
        month: _month,
        p: p,
        t: t,
        ar: t.ar,
      ),
    );
  }

  /// A line the screen owes him: marks that were cleared, or a payment that
  /// matches no bill. It is stated, never silent.
  Widget _notice(Palette p, String text, {VoidCallback? onDismiss}) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.ring),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.info_outline_rounded, size: 15, color: p.ink3),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: MoneyText.base(
                p,
                size: 11.5,
                color: p.ink2,
                height: 1.4,
                tracking: 0,
              ),
            ),
          ),
          if (onDismiss != null) ...<Widget>[
            const SizedBox(width: 8),
            GestureDetector(
              onTap: onDismiss,
              behavior: HitTestBehavior.opaque,
              child: Icon(Icons.close_rounded, size: 15, color: p.ink3),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final MoneyScope scope = MoneyScope.of(context);
    final Palette p = scope.palette;
    final MoneyStrings t = scope.strings;
    final MoneyData d = widget.store.data;
    final bool ar = t.ar;

    bool off(Bill b) => b.paused || b.skippedMonth == _month;

    final List<Bill> sorted = List<Bill>.of(d.bills)
      ..sort((Bill a, Bill b) => a.day.compareTo(b.day));
    final List<Bill> active = sorted.where((Bill b) => !off(b)).toList();
    // One currency at a time. A bill takes the currency of the account it is
    // filed against, so a list can hold two - and the two are never added: the
    // total is the money's own currency, and the rest is named below it.
    final Map<String, double> byCur = d.billsByCurrency(active);
    final Map<String, double> subsByCur = d.billsByCurrency(
      active.where((Bill b) => b.sub),
    );
    final double total = byCur[d.moneyCurrency] ?? 0;
    final double subs = subsByCur[d.moneyCurrency] ?? 0;
    final List<MapEntry<String, double>> otherCurBills =
        <MapEntry<String, double>>[
          for (final MapEntry<String, double> e in byCur.entries)
            if (e.key != d.moneyCurrency && e.value > 0.0001) e,
        ]..sort(
          (MapEntry<String, double> a, MapEntry<String, double> b) =>
              b.value.compareTo(a.value),
        );
    final int paidCount = active
        .where((Bill b) => widget.store.isBillPaid(b, _month))
        .length;

    final DateTime now = DateTime.now();
    final String today =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.only(bottom: Space.dockBand + bottomInset(context)),
      children: <Widget>[
        TopBar(
          title: t.bills,
          subtitle: t.subBills,
          actions: <Widget>[const ProfileButton()],
        ),
        const SizedBox(height: 4),
        MonthBar(
          label: periodLabel(
            _month,
            widget.store.data.settings.monthStart,
            ar: ar,
          ),
          onPrev: () => setState(() => _month = _shift(_month, -1)),
          onNext: () => setState(() => _month = _shift(_month, 1)),
        ),
        const SizedBox(height: 14),
        _BillsHero(
          label: t.billsThisMonth,
          value: formatMoney(total),
          valueNumber: total,
          // The currency these bills are actually in: a bill on a dollar
          // account used to be labelled in pounds.
          currency: currencyLabel(d.moneyCurrency, ar),
          paidLine:
              '${t.paidCount} ${formatCount(paidCount)} ${ar ? 'من' : 'of'} ${formatCount(active.length)}',
          subsLabel: t.subsTotal,
          subsValue:
              '${formatMoney(subs)} ${currencyLabel(d.moneyCurrency, ar)}',
          ar: ar,
        ),
        // Bills in another currency are named rather than added in or left out.
        if (otherCurBills.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.page, 0, Space.page, 8),
            child: Text(
              t.billsOtherCurrency(
                <String>[
                  for (final MapEntry<String, double> o in otherCurBills)
                    '${formatMoney(o.value)} ${currencyWord(o.key, ar)}',
                ].join(' · '),
              ),
              style: MoneyText.base(
                p,
                size: 11.5,
                color: p.ink3,
                height: 1.35,
                tracking: 0,
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.page, 8, Space.page, 0),
          child: Text(
            t.billsHint,
            style: MoneyText.base(
              p,
              size: 12,
              color: p.ink3,
              height: 1.45,
              tracking: 0,
            ),
          ),
        ),
        if (widget.store.clearedPaidMarks > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.page, 10, Space.page, 0),
            child: _notice(
              p,
              t.clearedMarks(widget.store.clearedPaidMarks),
              onDismiss: () =>
                  setState(() => widget.store.clearedPaidMarks = 0),
            ),
          ),
        if (widget.store.orphanPayments(_month).isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.page, 10, Space.page, 0),
            child: _notice(p, t.orphanPayment),
          ),
        CanvasSection(
          label: t.billsTitle,
          trailing: t.addBill,
          onTrailing: () => _openSheet(p, t),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (accountPending(widget.store) && sorted.isEmpty)
                AccountPending(
                  store: widget.store,
                  p: p,
                  t: t,
                  kind: SkeletonKind.bills,
                )
              else if (sorted.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: FadeIn(
                    child: Text(
                      t.noBills,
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
                for (final Bill b in sorted)
                  _BillLine(
                    bill: b,
                    month: _month,
                    today: today,
                    off: off(b),
                    paid: widget.store.isBillPaid(b, _month),
                    account: d.accountName(b.accountId),
                    billCurrency: d.currencyOfBill(b),
                    mainCurrency: d.moneyCurrency,
                    ar: ar,
                    t: t,
                    p: p,
                    onPay: () => _openPaySheet(p, t, b),
                    onResume: () => widget.store.setBillState(
                      b.id,
                      paused: false,
                      skippedMonth: '',
                    ),
                    onOpen: () => _openSheet(p, t, bill: b),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The tight hero: one number, and the two facts that explain it underneath.
class _BillsHero extends StatelessWidget {
  const _BillsHero({
    required this.label,
    required this.value,
    required this.valueNumber,
    required this.currency,
    required this.paidLine,
    required this.subsLabel,
    required this.subsValue,
    required this.ar,
  });

  final String label;
  final String value;

  /// The same figure as a number, so it arrives with the app's own motion
  /// rather than appearing between two frames.
  final double valueNumber;
  final String currency;
  final String paidLine;
  final String subsLabel;
  final String subsValue;
  final bool ar;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    return Container(
      margin: const EdgeInsets.fromLTRB(Space.page, 0, Space.page, 8),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.hero),
        gradient: LinearGradient(
          begin: const Alignment(-0.6, -1),
          end: const Alignment(0.6, 1),
          colors: <Color>[heroDeepOf(kAccent), heroMidOf(kAccent), kAccent],
          stops: const <double>[0, 0.55, 1],
        ),
        border: p.bright
            ? null
            : Border.all(color: Colors.white.withValues(alpha: 0.10)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: p.heroShadow,
            blurRadius: 40,
            spreadRadius: -18,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            // The section-head style exactly, so the letters shape the same way
            // there and here; white and full strength so the dots on ت and ي
            // stay apart instead of blurring into a bar.
            ar ? label : label.toUpperCase(),
            style: MoneyText.heroLabel(p, color: Colors.white),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: AnimatedAmount(
                      value: valueNumber,
                      builder: (BuildContext c, double v) => Text(
                        formatMoney(v),
                        style: MoneyText.base(
                          p,
                          size: 34,
                          w: FontWeight.w700,
                          color: Colors.white,
                          height: 1.05,
                          tracking: -0.02,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                currency,
                style: MoneyText.base(
                  p,
                  size: 13,
                  w: FontWeight.w600,
                  color: Colors.white.withValues(alpha: 0.8),
                  height: 1.1,
                  tracking: 0.02,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Text(
                paidLine,
                style: MoneyText.base(
                  p,
                  size: 11.5,
                  w: FontWeight.w500,
                  color: Colors.white.withValues(alpha: 0.82),
                  height: 1.2,
                  tracking: ar ? 0 : 0.01,
                ),
              ),
              const Spacer(),
              Text(
                subsLabel,
                style: MoneyText.base(
                  p,
                  size: 11.5,
                  w: FontWeight.w500,
                  color: Colors.white.withValues(alpha: 0.82),
                  height: 1.2,
                  tracking: ar ? 0 : 0.01,
                ),
              ),
              const SizedBox(width: 6),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  subsValue,
                  style: MoneyText.base(
                    p,
                    size: 11.5,
                    w: FontWeight.w700,
                    color: Colors.white,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BillLine extends StatelessWidget {
  const _BillLine({
    required this.bill,
    required this.month,
    required this.today,
    required this.off,
    required this.paid,
    required this.account,
    required this.billCurrency,
    required this.mainCurrency,
    required this.ar,
    required this.t,
    required this.p,
    required this.onPay,
    required this.onResume,
    required this.onOpen,
  });

  final Bill bill;
  final String month;
  final String today;
  final bool off;
  final bool paid;
  final String? account;

  /// The currency this bill's amount is in, and the one the total above it is
  /// in. The row prints its own only when the two differ.
  final String billCurrency;
  final String mainCurrency;
  final bool ar;
  final MoneyStrings t;
  final Palette p;
  final VoidCallback onPay;
  final VoidCallback onResume;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final String due = bill.dueIn(month);
    final bool late = !paid && !off && due.compareTo(today) < 0;
    final List<String> meta = <String>[
      off
          ? (bill.paused ? t.pausedTag : t.skippedTag)
          : (bill.sub ? t.subscription : t.billKind),
      '${t.dueLabel} ${formatCount(bill.day)}',
      if (account != null && account!.isNotEmpty) account!,
    ];

    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: p.ring)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: <Widget>[
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onOpen,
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
                      color: off || paid ? p.ink3 : null,
                      height: 1.25,
                      tracking: -0.01,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    meta.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
            ),
          ),
          const SizedBox(width: 10),
          if (late) ...<Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: p.neg.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                t.overdue,
                style: MoneyText.base(
                  p,
                  size: 10.5,
                  w: FontWeight.w700,
                  color: p.neg,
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
              // A row in another currency says so: a bare "60" under a total
              // in pounds reads as sixty pounds.
              billCurrency == mainCurrency
                  ? formatMoney(bill.amount)
                  : '${formatMoney(bill.amount)} ${currencyLabel(billCurrency, ar)}',
              style: MoneyText.base(
                p,
                size: 13.5,
                w: FontWeight.w600,
                color: off ? p.ink3 : null,
                height: 1.2,
                tracking: 0,
              ),
            ),
          ),
          // Pay opens the sheet that records the transaction. There is no
          // toggle here: a bill is paid because an entry says so.
          if (!off) ...<Widget>[
            const SizedBox(width: 10),
            GestureDetector(
              onTap: onPay,
              behavior: HitTestBehavior.opaque,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: paid
                      ? p.pos.withValues(alpha: 0.16)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: paid ? p.pos.withValues(alpha: 0.55) : p.accentLine,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (paid) ...<Widget>[
                      Icon(Icons.check_rounded, size: 13, color: p.pos),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      paid ? t.paidTag : t.payLabel,
                      style: MoneyText.base(
                        p,
                        size: 11,
                        w: FontWeight.w700,
                        color: paid ? p.pos : p.accentText,
                        height: 1.1,
                        tracking: 0,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          // Bringing a paused bill back sits at the trailing end, where it has
          // room for its own words and the name column stays put.
          if (off) ...<Widget>[
            const SizedBox(width: 8),
            GestureDetector(
              onTap: onResume,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: p.ring),
                ),
                child: Text(
                  t.resume,
                  style: MoneyText.base(
                    p,
                    size: 11,
                    w: FontWeight.w600,
                    color: p.ink2,
                    height: 1.1,
                    tracking: 0,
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

/// Add or edit one bill. Writes through the store, so it survives the tab.
/// The end of the path that sets a bill reminder: one place that says whether
/// the phone will actually show it, and the two ways to change that.
Future<void> showBillNoticeCheck(
  BuildContext context, {
  required MoneyStore store,
  required Palette p,
  required MoneyStrings t,
  required int day,
}) async {
  await Reminders.refresh();
  if (Reminders.granted) {
    store.showToast(t.billNotifOnBody);
    return;
  }
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    useSafeArea: true,
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (BuildContext ctx) => Directionality(
      textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
      child: Container(
        padding: EdgeInsets.fromLTRB(
          Space.page,
          18,
          Space.page,
          20 + bottomInset(ctx),
        ),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          border: Border.all(color: p.ring),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.notifications_off_rounded, size: 19, color: p.warn),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    t.notifOffTitle,
                    style: MoneyText.base(
                      p,
                      size: 17,
                      w: FontWeight.w700,
                      height: 1.2,
                      tracking: -0.01,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              t.billNotifOffBody(day),
              style: MoneyText.base(
                p,
                size: 12.5,
                color: p.ink3,
                height: 1.45,
                tracking: 0,
              ),
            ),
            const SizedBox(height: 16),
            GestureDetector(
              onTap: () async {
                Navigator.of(ctx).pop();
                final bool ok = await Reminders.ask(lang: store.uiLang);
                store.showToast(ok ? t.billNotifOnBody : t.remindersOffBody);
              },
              behavior: HitTestBehavior.opaque,
              child: Container(
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: kAccent,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  Reminders.canAsk ? t.notifAllow : t.remindersOpenSettings,
                  style: MoneyText.base(
                    p,
                    size: 13.5,
                    w: FontWeight.w700,
                    color: Colors.white,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: () => Navigator.of(ctx).pop(),
              behavior: HitTestBehavior.opaque,
              child: Container(
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.ring),
                ),
                child: Text(
                  t.notifLater,
                  style: MoneyText.base(
                    p,
                    size: 12.5,
                    w: FontWeight.w600,
                    color: p.ink2,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _BillSheet extends StatefulWidget {
  const _BillSheet({
    required this.store,
    required this.month,
    required this.p,
    required this.t,
    required this.ar,
    this.bill,
  });

  final MoneyStore store;
  final String month;
  final Bill? bill;
  final Palette p;
  final MoneyStrings t;
  final bool ar;

  @override
  State<_BillSheet> createState() => _BillSheetState();
}

class _BillSheetState extends State<_BillSheet> {
  late final TextEditingController _name = TextEditingController(
    text: widget.bill?.name ?? '',
  );
  late final TextEditingController _amount = TextEditingController(
    text: widget.bill == null
        ? ''
        : (widget.bill!.amount == widget.bill!.amount.roundToDouble()
              ? widget.bill!.amount.toStringAsFixed(0)
              : widget.bill!.amount.toString()),
  );
  // A new bill starts with an empty day field rather than a 1, so typing 25
  // does not make 125 - which used to save as day 31 and schedule the wrong
  // reminder.
  late final TextEditingController _day = TextEditingController(
    text: widget.bill == null ? '' : formatCount(widget.bill!.day),
  );
  late bool _sub = widget.bill?.sub ?? false;
  late bool _paused = widget.bill?.paused ?? false;
  late String _accountId =
      widget.bill?.accountId ??
      (widget.store.data.accounts.isEmpty
          ? ''
          : widget.store.data.accounts.first.id);
  late String _categoryId = widget.bill?.categoryId ?? '';
  // When it starts and when it stops. A new bill starts in the period he is in,
  // which is the period he is looking at when he adds it.
  late String _startMonth =
      widget.bill?.startMonth ??
      (widget.store.data.month.isEmpty
          ? DateTime.now().toIso8601String().substring(0, 7)
          : widget.store.data.month);

  /// The end this bill already carries, if any. An existing end opens as a
  /// date he can change; a new one starts with no end.
  late String _endMonth = widget.bill?.endMonth ?? '';
  late int _endMode = _endMonth.isEmpty ? 0 : 2;
  late int _endAfter = 12;
  late final TextEditingController _endAfterText = TextEditingController(
    text: '$_endAfter',
  );
  late String _endOn = _endMonth;
  String _error = '';

  @override
  void initState() {
    super.initState();
    if (reviewSheet == 'delete' && widget.bill != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _delete();
      });
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _day.dispose();
    _endAfterText.dispose();
    super.dispose();
  }

  /// The last period this bill falls due in, from the three choices: none, a
  /// number of months from the start, or a month he picked.
  String _resolvedEnd() {
    if (_endMode == 0) return '';
    if (_endMode == 2) return _endOn;
    final int typed =
        int.tryParse(toLatinDigits(_endAfterText.text.trim())) ?? _endAfter;
    final int months = typed.clamp(1, 120);
    if (months <= 0 || _startMonth.isEmpty) return '';
    _endAfter = months;
    final List<String> p = _startMonth.split('-');
    int y = int.tryParse(p.first) ?? DateTime.now().year;
    int m = int.tryParse(p.length > 1 ? p[1] : '1') ?? 1;
    m += months - 1;
    while (m > 12) {
      m -= 12;
      y += 1;
    }
    return '$y-${m.toString().padLeft(2, '0')}';
  }

  /// A month and year to pick from: the twelve before this one and the twelve
  /// after it, which covers a bill that started last year and a plan that runs
  /// into next.
  Future<void> _pickMonth(
    Palette p,
    MoneyStrings t,
    String current,
    ValueChanged<String> onPick,
  ) async {
    final DateTime now = DateTime.now();
    final List<String> months = <String>[];
    for (int i = -12; i <= 12; i++) {
      int y = now.year;
      int m = now.month + i;
      while (m < 1) {
        m += 12;
        y -= 1;
      }
      while (m > 12) {
        m -= 12;
        y += 1;
      }
      months.add('$y-${m.toString().padLeft(2, '0')}');
    }
    final List<String> labels = <String>[
      for (final String m in months) periodLabel(m, 1, ar: t.ar),
    ];
    final int? at = await showPickerList(
      context,
      title: t.startsLabel,
      options: labels,
      selected: months.indexOf(current),
      p: p,
      t: t,
      ar: t.ar,
      store: widget.store,
    );
    if (at == null || at < 0 || at >= months.length) return;
    onPick(months[at]);
  }

  Future<void> _save() async {
    final String name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = widget.t.errName);
      return;
    }
    final bool dup = widget.store.data.bills.any(
      (Bill b) =>
          b.id != widget.bill?.id &&
          b.name.trim().toLowerCase() == name.toLowerCase(),
    );
    if (dup) {
      setState(() => _error = widget.t.errDuplicateBill);
      return;
    }
    final double? amount = double.tryParse(
      toLatinDigits(_amount.text.trim()).replaceAll(',', ''),
    );
    if (amount == null || amount <= 0) {
      setState(() => _error = widget.t.errAmount);
      return;
    }
    final int? day = parseDueDay(_day.text);
    if (day == null) {
      setState(() => _error = widget.t.errDueDay);
      return;
    }
    final Bill bill = Bill(
      id: widget.bill?.id ?? widget.store.nextBillId(),
      name: name,
      amount: amount,
      sub: _sub,
      day: day,
      paidMonths: widget.bill?.paidMonths ?? const <String>[],
      skippedMonth: widget.bill?.skippedMonth ?? '',
      paused: _paused,
      accountId: _accountId,
      // A bill he never gave a category gets the one its own name points at,
      // so the payment it makes lands where the bill belongs.
      categoryId: _categoryId.isEmpty
          ? widget.store.categoryForName(name)
          : _categoryId,
      startMonth: _startMonth,
      endMonth: _resolvedEnd(),
    );
    await widget.store.upsertBill(bill);
    if (!mounted) return;
    Navigator.of(context).pop();
    // A reminder he just set has to end somewhere that says whether the phone
    // will actually show it. A paused bill says nothing, so it asks nothing.
    if (!_paused)
      await showBillNoticeCheck(
        context,
        store: widget.store,
        p: widget.p,
        t: widget.t,
        day: day,
      );
  }

  Future<void> _delete() async {
    final String? id = widget.bill?.id;
    if (id == null) return;
    final Palette p = widget.p;
    final bool gone =
        await showDialog<bool>(
          context: context,
          builder: (BuildContext ctx) => AlertDialog(
            backgroundColor: p.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: p.ring),
            ),
            title: Text(
              widget.t.confirmDeleteBill,
              style: MoneyText.base(
                p,
                size: 16,
                w: FontWeight.w700,
                height: 1.3,
                tracking: 0,
              ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(
                  widget.t.keep,
                  style: MoneyText.base(
                    p,
                    size: 13.5,
                    w: FontWeight.w600,
                    color: p.ink2,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: Text(
                  widget.t.delete,
                  style: MoneyText.base(
                    p,
                    size: 13.5,
                    w: FontWeight.w700,
                    color: p.neg,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
              ),
            ],
          ),
        ) ??
        false;
    if (!gone) return;
    await widget.store.deleteBill(id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = widget.p;
    final MoneyStrings t = widget.t;
    final bool ar = widget.ar;
    final double bottom = MediaQuery.of(context).viewInsets.bottom;

    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottom),
        child: Container(
          decoration: BoxDecoration(
            color: p.sheet,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
            border: Border.all(color: p.ring),
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: p.ring,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      widget.bill == null ? t.addBill : t.editBill,
                      style: MoneyText.base(
                        p,
                        size: 17,
                        w: FontWeight.w700,
                        height: 1.2,
                        tracking: -0.01,
                      ),
                    ),
                  ),
                  if (widget.bill != null)
                    GestureDetector(
                      onTap: _delete,
                      child: Text(
                        t.delete,
                        style: MoneyText.base(
                          p,
                          size: 13,
                          w: FontWeight.w600,
                          color: p.neg,
                          height: 1.2,
                          tracking: 0,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              _field(
                p,
                t.billName,
                _name,
                TextInputType.text,
                t.billNamePlaceholder,
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _field(
                      p,
                      t.amount,
                      _amount,
                      const TextInputType.numberWithOptions(decimal: true),
                      '0',
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 96,
                    child: _field(
                      p,
                      t.dueDay,
                      _day,
                      TextInputType.number,
                      '1',
                      digits: 2,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // When it starts, and when it stops. A rent or a subscription has
              // no end; a loan or an installment plan runs its months and then
              // stops, without deleting itself or its history.
              Text(t.startsLabel.toUpperCase(), style: MoneyText.label(p)),
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => _pickMonth(
                  p,
                  t,
                  _startMonth,
                  (String m) => setState(() {
                    _startMonth = m;
                    if (_endMode == 2 && _endOn.compareTo(m) < 0) _endOn = m;
                  }),
                ),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  height: 46,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: AlignmentDirectional.centerStart,
                  decoration: BoxDecoration(
                    color: p.surface2,
                    borderRadius: BorderRadius.circular(Radii.chip),
                    border: Border.all(color: p.ring),
                  ),
                  child: Text(
                    _startMonth.isEmpty
                        ? t.startsAlways
                        : periodLabel(_startMonth, 1, ar: t.ar),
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
              const SizedBox(height: 14),
              Text(t.endsLabel.toUpperCase(), style: MoneyText.label(p)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  _choice(
                    p,
                    t.endsNever,
                    _endMode == 0,
                    () => setState(() => _endMode = 0),
                  ),
                  _choice(
                    p,
                    t.endsAfter,
                    _endMode == 1,
                    () => setState(() => _endMode = 1),
                  ),
                  _choice(
                    p,
                    t.endsOn,
                    _endMode == 2,
                    () => setState(() {
                      _endMode = 2;
                      if (_endOn.isEmpty) _endOn = _startMonth;
                    }),
                  ),
                ],
              ),
              if (_endMode == 1) ...<Widget>[
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    for (final int n in <int>[6, 12, 24])
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: _choice(
                          p,
                          t.billMonths(n),
                          _endAfter == n,
                          () => setState(() {
                            _endAfter = n;
                            _endAfterText.text = '$n';
                          }),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                // The presets are shortcuts, not the range: an installment can
                // be ten months or thirty, so the number is his to type.
                SizedBox(
                  width: 140,
                  child: _field(
                    p,
                    t.monthsUnit,
                    _endAfterText,
                    TextInputType.number,
                    '12',
                  ),
                ),
              ],
              if (_endMode == 2) ...<Widget>[
                const SizedBox(height: 10),
                GestureDetector(
                  onTap: () => _pickMonth(
                    p,
                    t,
                    _endOn.isEmpty ? _startMonth : _endOn,
                    (String m) => setState(() => _endOn = m),
                  ),
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    height: 46,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: AlignmentDirectional.centerStart,
                    decoration: BoxDecoration(
                      color: p.surface2,
                      borderRadius: BorderRadius.circular(Radii.chip),
                      border: Border.all(color: p.ring),
                    ),
                    child: Text(
                      periodLabel(
                        _endOn.isEmpty ? _startMonth : _endOn,
                        1,
                        ar: t.ar,
                      ),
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
              ],
              const SizedBox(height: 14),
              Text(t.kindLabel.toUpperCase(), style: MoneyText.label(p)),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  _choice(
                    p,
                    t.billKind,
                    !_sub,
                    () => setState(() => _sub = false),
                  ),
                  const SizedBox(width: 8),
                  _choice(
                    p,
                    t.subscription,
                    _sub,
                    () => setState(() => _sub = true),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(t.account.toUpperCase(), style: MoneyText.label(p)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final Account a in widget.store.data.accounts)
                    _choice(
                      p,
                      a.name,
                      _accountId == a.id,
                      () => setState(() => _accountId = a.id),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Text(t.category.toUpperCase(), style: MoneyText.label(p)),
              const SizedBox(height: 8),
              GestureDetector(
                onTap: _pickCategory,
                child: Container(
                  height: 46,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: p.surface2,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: p.ring),
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          _categoryName(),
                          style: MoneyText.base(
                            p,
                            size: 13.5,
                            w: FontWeight.w600,
                            color: _categoryId.isEmpty ? p.ink3 : p.ink,
                            height: 1.2,
                            tracking: 0,
                          ),
                        ),
                      ),
                      Icon(Icons.expand_more_rounded, size: 20, color: p.ink3),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      t.pausedTag,
                      style: MoneyText.base(
                        p,
                        size: 13,
                        w: FontWeight.w500,
                        color: p.ink2,
                        height: 1.2,
                        tracking: 0,
                      ),
                    ),
                  ),
                  Switch(
                    value: _paused,
                    onChanged: (bool v) => setState(() => _paused = v),
                    activeThumbColor: kAccent,
                  ),
                ],
              ),
              if (_error.isNotEmpty) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  _error,
                  style: MoneyText.base(
                    p,
                    size: 12,
                    w: FontWeight.w500,
                    color: p.neg,
                    height: 1.3,
                    tracking: 0,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  Expanded(
                    child: GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        height: 46,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: p.surface2,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: p.ring),
                        ),
                        child: Text(
                          t.cancel,
                          style: MoneyText.base(
                            p,
                            size: 13.5,
                            w: FontWeight.w600,
                            color: p.ink2,
                            height: 1.2,
                            tracking: 0,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: GestureDetector(
                      onTap: _save,
                      child: Container(
                        height: 46,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: kAccent,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          t.save,
                          style: MoneyText.base(
                            p,
                            size: 13.5,
                            w: FontWeight.w700,
                            color: Colors.white,
                            height: 1.2,
                            tracking: 0,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _categoryName() {
    if (_categoryId.isEmpty) return widget.t.chooseCategory;
    final Category? c = widget.store.data.categoryOf(_categoryId);
    return c == null ? _categoryId : c.name(widget.ar);
  }

  /// The bill's category, chosen once here so every payment it makes carries
  /// it. Sub-categories are listed under their main one, since that is the
  /// level a bill like Rent or Internet actually lives at.
  Future<void> _pickCategory() async {
    final Palette p = widget.p;
    final bool ar = widget.ar;
    final MoneyStrings t = widget.t;
    final List<Category> cats = widget.store.data.categories
        .where((Category c) => !isIncomeId(c.id) && !isIncomeId(c.group))
        .toList();
    final String? picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useSafeArea: true,
      sheetAnimationStyle: kSheetStyle,
      builder: (BuildContext ctx) => Directionality(
        textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.8,
          ),
          padding: EdgeInsets.fromLTRB(20, 14, 20, 16 + bottomInset(ctx)),
          decoration: BoxDecoration(
            color: p.sheet,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(Radii.panel),
            ),
            border: Border.all(color: p.ring),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                t.category,
                style: MoneyText.base(
                  p,
                  size: 15,
                  w: FontWeight.w700,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: <Widget>[
                    for (final Category c in cats)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => Navigator.of(ctx).pop(c.id),
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            c.isMain ? 0 : 18,
                            11,
                            0,
                            11,
                          ),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  c.name(ar),
                                  style: MoneyText.base(
                                    p,
                                    size: c.isMain ? 13.5 : 13,
                                    w: c.isMain
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: c.isMain ? p.ink : p.ink2,
                                    height: 1.2,
                                    tracking: 0,
                                  ),
                                ),
                              ),
                              if (c.id == _categoryId)
                                Icon(
                                  Icons.check_rounded,
                                  size: 18,
                                  color: p.accentText,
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
        ),
      ),
    );
    if (picked != null && mounted) setState(() => _categoryId = picked);
  }

  Widget _field(
    Palette p,
    String label,
    TextEditingController c,
    TextInputType type,
    String hint, {
    // A day of the month is two digits; an amount is not. One limiter of 3 on
    // every numeric field was why a bill could not be entered above 999.
    int digits = 9,
  }) {
    final bool numeric =
        type == TextInputType.number ||
        type == const TextInputType.numberWithOptions(decimal: true);
    final bool ar = widget.ar;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label.toUpperCase(), style: MoneyText.label(p)),
        const SizedBox(height: 6),
        TextField(
          controller: c,
          keyboardType: type,
          textDirection: numeric
              ? TextDirection.ltr
              : (ar ? TextDirection.rtl : TextDirection.ltr),
          textAlign: numeric || ar ? TextAlign.right : TextAlign.left,
          inputFormatters:
              type == const TextInputType.numberWithOptions(decimal: true) ||
                  type == TextInputType.number
              ? <TextInputFormatter>[
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                  LengthLimitingTextInputFormatter(digits + 2),
                ]
              : null,
          style: MoneyText.base(
            p,
            size: 14,
            w: FontWeight.w600,
            height: 1.3,
            tracking: 0,
          ),
          decoration: InputDecoration(
            isDense: true,
            hintText: hint,
            hintStyle: MoneyText.base(
              p,
              size: 13,
              color: p.ink3,
              height: 1.3,
              tracking: 0,
            ),
            filled: true,
            fillColor: p.surface2,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: p.ring),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: p.ring),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: kAccent, width: 1.4),
            ),
          ),
        ),
      ],
    );
  }

  Widget _choice(Palette p, String label, bool on, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: on ? kAccent : p.surface2,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: on ? kAccent : p.ring),
        ),
        child: Text(
          label,
          style: MoneyText.base(
            p,
            size: 12,
            w: FontWeight.w600,
            color: on ? Colors.white : p.ink2,
            height: 1.1,
            tracking: 0,
          ),
        ),
      ),
    );
  }
}

/// Paying a bill records a transaction. The bill reads paid because that entry
/// exists, so this sheet never sets a flag of its own, and un-paying deletes the
/// entry behind a confirm that names it.
class _PaySheet extends StatefulWidget {
  const _PaySheet({
    required this.store,
    required this.bill,
    required this.month,
    required this.p,
    required this.t,
    required this.ar,
  });

  final MoneyStore store;
  final Bill bill;
  final String month;
  final Palette p;
  final MoneyStrings t;
  final bool ar;

  @override
  State<_PaySheet> createState() => _PaySheetState();
}

class _PaySheetState extends State<_PaySheet> {
  late final TextEditingController _amount = TextEditingController(
    text: _plain(widget.bill.amount),
  );
  late final TextEditingController _date = TextEditingController(
    text: prettyDate(_defaultDate(widget.month), ar: widget.t.ar),
  );

  /// The accounts this bill can be paid from: those in its own currency. A
  /// bill's amount is a bare number, and the account it is filed against is
  /// what makes it pounds or dollars, so paying from another currency would
  /// write one currency's figure into another currency's balance.
  List<Account> get _payFrom => widget.store.data.accountsForBill(widget.bill);
  late String _accountId = widget.bill.accountId.isNotEmpty
      ? widget.bill.accountId
      : (_payFrom.isEmpty ? '' : _payFrom.first.id);
  bool _confirmDelete = false;
  String _error = '';

  /// The amount the field opens with, grouped the way the row above groups it,
  /// so one screen never prints 6000 above 6,000. Parsing strips the commas.
  static String _plain(double v) =>
      localizeDigits(v == v.roundToDouble() ? formatMoney(v) : v.toString());

  /// Today, unless the month he is looking at is a different one, in which case
  /// the first of that month, so a payment never lands outside the month shown.
  static String _defaultDate(String month) {
    final DateTime n = DateTime.now();
    final String today =
        '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
    return today.substring(0, 7) == month ? today : '$month-01';
  }

  @override
  void dispose() {
    _amount.dispose();
    _date.dispose();
    super.dispose();
  }

  List<Entry> get _payments =>
      widget.store.billPayments(widget.bill, widget.month);

  /// The currency of the money this sheet is moving: the account it will be
  /// paid from, which the sheet has already limited to the bill's own
  /// currency. The field, the paid rows and the delete question all say it -
  /// a bill on a dollar wallet used to say pounds in all three places.
  String get _payCurrency => _accountId.isEmpty
      ? widget.store.data.currencyOfBill(widget.bill)
      : widget.store.data.currencyOfAccount(_accountId);

  Future<void> _record() async {
    final double? amount = double.tryParse(
      toLatinDigits(_amount.text.trim()).replaceAll(',', ''),
    );
    if (amount == null || amount <= 0) {
      setState(() => _error = widget.t.errAmount);
      return;
    }
    // The field shows a date the way the app writes one - "18 Dec 2026" - and
    // still accepts the plain yyyy-mm-dd he may type. Either way it is stored
    // as yyyy-mm-dd, which is what the rest of the app reads.
    final String date = parseDateInput(_date.text);
    if (date.isEmpty) {
      setState(() => _error = widget.t.errDate);
      return;
    }
    if (_accountId.isEmpty) {
      setState(() => _error = widget.t.errAccount);
      return;
    }
    final Entry? paid = await widget.store.payBill(
      widget.bill,
      accountId: _accountId,
      amount: amount,
      date: date,
    );
    if (!mounted) return;
    // A refusal is said on the sheet that caused it, and the sheet stays open so
    // he can pick another account. Closing it would look like the payment went.
    if (paid == null) {
      setState(
        () => _error = widget.t.payCurrencyMismatch(
          currencyLabel(
            widget.store.data.currencyOfBill(widget.bill),
            widget.t.ar,
          ),
        ),
      );
      return;
    }
    widget.store.showToast(widget.t.paymentRecorded);
    Navigator.of(context).pop();
  }

  Future<void> _delete(Entry e) async {
    if (!_confirmDelete) {
      setState(() => _confirmDelete = true);
      return;
    }
    await widget.store.unpayBill(widget.bill, widget.month);
    if (!mounted) return;
    widget.store.showToast(widget.t.paymentDeleted);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = widget.p;
    final MoneyStrings t = widget.t;
    final bool ar = widget.ar;
    final List<Entry> payments = _payments;
    final bool paid = payments.isNotEmpty;
    final double bottom = MediaQuery.of(context).viewInsets.bottom;

    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottom),
        child: Container(
          decoration: BoxDecoration(
            color: p.sheet,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
            border: Border.all(color: p.ring),
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: p.ring,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                t.payTitle,
                style: MoneyText.base(
                  p,
                  size: 17,
                  w: FontWeight.w700,
                  height: 1.2,
                  tracking: -0.01,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                widget.bill.name,
                style: MoneyText.base(
                  p,
                  size: 12.5,
                  color: p.ink3,
                  height: 1.3,
                  tracking: 0,
                ),
              ),
              const SizedBox(height: 16),
              if (paid) ...<Widget>[
                for (final Entry e in payments) ...<Widget>[
                  Container(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    decoration: BoxDecoration(
                      color: p.surface2,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: p.ring),
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          Icons.check_circle_rounded,
                          size: 16,
                          color: p.pos,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          // The figure sits at the row's leading edge in both
                          // directions, so it never runs into the date.
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Directionality(
                              textDirection: TextDirection.ltr,
                              child: Text(
                                '${formatMoney(e.amount)} ${currencyLabel(_payCurrency, ar)}',
                                style: MoneyText.base(
                                  p,
                                  size: 13,
                                  w: FontWeight.w700,
                                  height: 1.2,
                                  tracking: 0,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          e.date,
                          textDirection: TextDirection.ltr,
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
                  ),
                  const SizedBox(height: 10),
                ],
                if (_confirmDelete) ...<Widget>[
                  Text(
                    t.deletePaymentQ(
                      '${formatMoney(payments.first.amount)} ${currencyLabel(_payCurrency, ar)}',
                      widget.bill.name,
                      payments.first.date,
                    ),
                    style: MoneyText.base(
                      p,
                      size: 12,
                      color: p.neg,
                      height: 1.4,
                      tracking: 0,
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _button(
                        p,
                        t.deletePayment,
                        () => _delete(payments.first),
                        danger: true,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _button(
                        p,
                        t.cancel,
                        () => Navigator.of(context).pop(),
                      ),
                    ),
                  ],
                ),
              ] else ...<Widget>[
                // The unit, because the card behind this sheet says "500 EGP"
                // and this field said "500". It is the account's currency, not
                // a fixed one.
                _field(
                  p,
                  '${t.payAmountLabel} (${currencyLabel(_payCurrency, ar)})',
                  _amount,
                  const TextInputType.numberWithOptions(decimal: true),
                  '0',
                ),
                const SizedBox(height: 12),
                // A date the way the rest of the app writes one. The field still
                // holds yyyy-mm-dd, which is what is parsed and stored.
                _field(
                  p,
                  t.payDateLabel,
                  _date,
                  TextInputType.text,
                  '18 Dec 2026',
                ),
                const SizedBox(height: 14),
                Text(t.paidFrom.toUpperCase(), style: MoneyText.label(p)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final Account a in _payFrom)
                      _choice(
                        p,
                        a.name,
                        a.id == _accountId,
                        () => setState(() => _accountId = a.id),
                      ),
                    if (_payFrom.isEmpty)
                      Text(
                        t.payCurrencyMismatch(
                          currencyLabel(
                            widget.store.data.currencyOfBill(widget.bill),
                            t.ar,
                          ),
                        ),
                        style: MoneyText.base(
                          p,
                          size: 12,
                          color: p.ink2,
                          height: 1.4,
                          tracking: 0,
                        ),
                      ),
                  ],
                ),
                if (_error.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 10),
                  Text(
                    _error,
                    style: MoneyText.base(
                      p,
                      size: 11.5,
                      color: p.neg,
                      height: 1.35,
                      tracking: 0,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                _button(p, t.recordPayment, _record, solid: true),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(
    Palette p,
    String label,
    TextEditingController c,
    TextInputType type,
    String hint,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label.toUpperCase(), style: MoneyText.label(p)),
        const SizedBox(height: 6),
        Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: AlignmentDirectional.centerStart,
          decoration: BoxDecoration(
            color: p.surface2,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: p.ring),
          ),
          child: TextField(
            controller: c,
            keyboardType: type,
            style: MoneyText.base(
              p,
              size: 13.5,
              w: FontWeight.w600,
              height: 1.2,
              tracking: 0,
            ),
            decoration: InputDecoration(
              isDense: true,
              border: InputBorder.none,
              hintText: hint,
              hintStyle: MoneyText.base(
                p,
                size: 13.5,
                color: p.ink3,
                height: 1.2,
                tracking: 0,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _choice(Palette p, String label, bool on, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: on ? kAccent.withValues(alpha: 0.12) : p.surface2,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: on ? kAccent : p.ring),
        ),
        child: Text(
          label,
          style: MoneyText.base(
            p,
            size: 12.5,
            w: on ? FontWeight.w700 : FontWeight.w600,
            color: on ? p.accentText : p.ink2,
            height: 1.2,
            tracking: 0,
          ),
        ),
      ),
    );
  }

  Widget _button(
    Palette p,
    String label,
    VoidCallback onTap, {
    bool solid = false,
    bool danger = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: solid
              ? kAccent
              : (danger ? p.neg.withValues(alpha: 0.14) : p.surface2),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: solid
                ? kAccent
                : (danger ? p.neg.withValues(alpha: 0.5) : p.ring),
          ),
        ),
        child: Text(
          label,
          style: MoneyText.base(
            p,
            size: 13,
            w: FontWeight.w700,
            color: solid ? Colors.white : (danger ? p.neg : p.ink2),
            height: 1.2,
            tracking: 0,
          ),
        ),
      ),
    );
  }
}

/// A stored date shown the way the rest of the app writes one.
String prettyDate(String raw, {bool ar = false}) {
  final List<String> parts = raw.split('-');
  if (parts.length != 3) return raw;
  final int? y = int.tryParse(parts[0]);
  final int? m = int.tryParse(parts[1]);
  final int? d = int.tryParse(parts[2]);
  if (y == null ||
      m == null ||
      d == null ||
      m < 1 ||
      m > 12 ||
      d < 1 ||
      d > 31) {
    return raw;
  }
  final String name = (ar ? kMonthNamesAr : kMonthNames)[m - 1];
  // The field shows the date the way the screen writes dates, so its digits
  // follow the interface too. parseDateInput reads them back either way.
  return localizeDigits(ar ? '$d $name $y' : '$d ${name.substring(0, 3)} $y');
}

/// A date he typed, in either the pretty form or the plain one, as
/// yyyy-mm-dd. Empty when it is neither.
String parseDateInput(String raw) {
  final String text = toLatinDigits(raw).trim();
  final Match? iso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(text);
  if (iso != null) return text;
  final Match? pretty = RegExp(r'^(\d{1,2})\s+(\S+)\s+(\d{4})$')
      .firstMatch(text);
  if (pretty == null) return '';
  final String word = pretty.group(2)!;
  int m = 0;
  final String lower = word.toLowerCase();
  if (lower.length >= 3) {
    const List<String> en = <String>[
      'jan',
      'feb',
      'mar',
      'apr',
      'may',
      'jun',
      'jul',
      'aug',
      'sep',
      'oct',
      'nov',
      'dec',
    ];
    m = en.indexOf(lower.substring(0, 3)) + 1;
  }
  if (m == 0) {
    for (int k = 0; k < kMonthNamesAr.length; k++) {
      if (kMonthNamesAr[k] == word) {
        m = k + 1;
        break;
      }
    }
  }
  if (m == 0) return '';
  final int? d = int.tryParse(pretty.group(1)!);
  final int? y = int.tryParse(pretty.group(3)!);
  if (d == null || y == null || d < 1 || d > 31) return '';
  return '$y-${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
}
