/// Installments: the plans he is paying off, each one a total split over
/// months the app worked out for him.
///
/// The screen owns the store, the sheet only describes a plan. A plan is paid
/// month by month, so paying and unpaying happen on the plan's own sheet, one
/// row per payment, and the list shows how far along each plan is.
library;

import 'package:flutter/material.dart';

import '../data/format.dart';
import '../data/ids.dart';
import '../data/installment.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../design/components.dart';
import '../design/motion.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';
import 'installment_ui.dart';

class InstallmentsScreen extends StatefulWidget {
  const InstallmentsScreen({super.key, required this.store});

  final MoneyStore store;

  @override
  State<InstallmentsScreen> createState() => _InstallmentsScreenState();
}

class _InstallmentsScreenState extends State<InstallmentsScreen> {
  MoneyStore get _store => widget.store;

  /// A new plan, or an existing one opened for its payments.
  Future<void> _openSheet({Installment? plan}) async {
    final Palette palette = _store.lightTheme ? Palette.light : Palette.dark;
    final MoneyStrings strings = MoneyStrings(_store.uiLang);
    await showModalBottomSheet<void>(
      useSafeArea: true,
      context: context,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 560),
      sheetAnimationStyle: kSheetStyle,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        if (plan != null) {
          return _PlanSheet(
            store: _store,
            plan: plan,
            p: palette,
            t: strings,
            onChanged: () {
              if (mounted) setState(() {});
            },
          );
        }
        return Container(
          decoration: BoxDecoration(
            color: palette.canvas,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: InstallmentSheetBody(
            p: palette,
            t: strings,
            onSavePlan: (Installment typed) async {
              final Installment plan = Installment(
                id: newId(),
                name: typed.name.trim(),
                total: typed.total,
                count: typed.count,
                firstMonth: typed.firstMonth,
                dueDay: typed.dueDay,
              );
              final bool saved = await _store.saveInstallment(plan);
              if (!ctx.mounted) return;
              Navigator.of(ctx).pop();
              if (!saved && mounted) {
                _store.showToast(strings.installmentNotSaved);
              }
              if (mounted) setState(() {});
            },
          ),
        );
      },
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // This screen is pushed as a route, so it sits beside the app's home and
    // not under the MoneyScope that wraps it. Reading the scope here is what
    // left it blank on his phone: in a release build that read throws and the
    // route draws nothing. It builds its own scope from the store, the way the
    // category tree and the settings pages do.
    final Palette p = _store.lightTheme ? Palette.light : Palette.dark;
    final MoneyStrings t = MoneyStrings(_store.uiLang);
    final MoneyData d = _store.data;
    final bool ar = t.ar;

    final List<Installment> plans = <Installment>[...d.installments]
      ..sort((Installment a, Installment b) {
        final InstallmentPayment? na = a.next();
        final InstallmentPayment? nb = b.next();
        if (na == null && nb == null) return a.name.compareTo(b.name);
        if (na == null) return 1;
        if (nb == null) return -1;
        return na.date.compareTo(nb.date);
      });

    double left = 0;
    int paymentsLeft = 0;
    for (final Installment plan in plans) {
      if (plan.paused) continue;
      left += plan.remaining;
      paymentsLeft += plan.count - plan.paidCount;
    }

    return AnimatedBuilder(
      animation: _store,
      builder: (BuildContext context, Widget? _) => Directionality(
        textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
        child: MoneyScope(
          palette: p,
          strings: t,
          rtl: ar,
          store: _store,
          child: _screen(p, t, plans, left, paymentsLeft),
        ),
      ),
    );
  }

  Widget _screen(
    Palette p,
    MoneyStrings t,
    List<Installment> plans,
    double left,
    int paymentsLeft,
  ) {
    final bool ar = t.ar;
    return Scaffold(
      backgroundColor: p.canvas,
      // Its own soft shadow rather than Material's elevation, which draws as a
      // hard black ring wherever the surface behind it is flat.
      floatingActionButton: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: kAccent.withValues(alpha: 0.35),
              blurRadius: 22,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: FloatingActionButton.extended(
          onPressed: () => _openSheet(),
          elevation: 0,
          focusElevation: 0,
          hoverElevation: 0,
          highlightElevation: 0,
          backgroundColor: kAccent,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          icon: const Icon(Icons.add_rounded, size: 20),
          label: Text(
            t.installmentNew,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
        ),
      ),
      body: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(
          bottom: Space.dockBand + bottomInset(context),
        ),
        children: <Widget>[
          TopBar(
            title: t.installments,
            subtitle: t.subInstallments,
            showPrivacy: false,
            leading: GestureDetector(
              onTap: () => Navigator.of(context).maybePop(),
              behavior: HitTestBehavior.opaque,
              child: Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: p.surface2,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.rim),
                ),
                child: Icon(
                  ar ? Icons.chevron_right_rounded : Icons.chevron_left_rounded,
                  size: 20,
                  color: p.ink2,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (plans.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.page, 40, Space.page, 0),
              child: Column(
                children: <Widget>[
                  Icon(Icons.receipt_long_rounded, size: 34, color: p.ink3),
                  const SizedBox(height: 12),
                  Text(
                    t.installmentEmpty,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.ink2, fontSize: 14, height: 1.5),
                  ),
                ],
              ),
            )
          else ...<Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.page, 0, Space.page, 12),
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: p.heroGradient,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      t.installmentRemaining.toUpperCase(),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.72),
                        fontSize: 10.5,
                        letterSpacing: 1.1,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      formatMoney(left),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 32,
                        height: 1.05,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.6,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      t.installmentSummary(plans.length, paymentsLeft),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.82),
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            for (final Installment plan in plans)
              Padding(
                padding: const EdgeInsets.fromLTRB(Space.page, 0, Space.page, 10),
                child: InstallmentCard(
                  p: p,
                  t: t,
                  plan: plan,
                  onTap: () => _openSheet(plan: plan),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// One plan, opened: every payment in order, with the one tap that marks it
/// paid or takes it back, and the delete that removes the plan and its rows.
class _PlanSheet extends StatefulWidget {
  const _PlanSheet({
    required this.store,
    required this.plan,
    required this.p,
    required this.t,
    this.onChanged,
  });

  final MoneyStore store;
  final Installment plan;
  final Palette p;
  final MoneyStrings t;
  final VoidCallback? onChanged;

  @override
  State<_PlanSheet> createState() => _PlanSheetState();
}

class _PlanSheetState extends State<_PlanSheet> {
  late Installment _plan = widget.plan;

  Installment get _live => widget.store.data.installments
      .where((Installment p) => p.id == widget.plan.id)
      .firstOrNull ??
      _plan;

  Future<void> _toggle(InstallmentPayment payment) async {
    final Installment plan = _live;
    final bool paid = plan.paidMonths.contains(payment.month);
    if (paid) {
      await widget.store.unpayInstallment(plan, payment.month);
    } else {
      await widget.store.payInstallment(plan, payment.month);
    }
    if (!mounted) return;
    setState(() => _plan = _live);
    widget.onChanged?.call();
  }

  Future<void> _delete() async {
    await widget.store.deleteInstallment(_live);
    if (!mounted) return;
    Navigator.of(context).pop();
    widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = widget.p;
    final MoneyStrings t = widget.t;
    final Installment plan = _live;
    final bool ar = t.ar;
    final List<InstallmentPayment> rows = plan.schedule;

    return Container(
      decoration: BoxDecoration(
        color: p.canvas,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 26),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: p.rim,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    plan.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: p.ink,
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  '${formatMoney(plan.total)} ${currencyLabel('EGP', ar)}',
                  style: TextStyle(color: p.ink2, fontSize: 13),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${t.installmentPer} ${formatMoney(plan.perPayment)} · '
              '${t.installmentOf(plan.paidCount, plan.count)} ${t.installmentPaidOf}',
              style: TextStyle(color: p.ink3, fontSize: 12),
            ),
            const SizedBox(height: 16),
            for (final InstallmentPayment row in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _PaymentRow(
                  p: p,
                  t: t,
                  plan: plan,
                  payment: row,
                  onTap: () => _toggle(row),
                ),
              ),
            const SizedBox(height: 6),
            GestureDetector(
              onTap: _delete,
              behavior: HitTestBehavior.opaque,
              child: Container(
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: p.surface2,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.rim),
                ),
                child: Text(
                  t.delete,
                  style: TextStyle(
                    color: p.neg,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One payment of one plan: the month, what it costs, and its mark.
class _PaymentRow extends StatelessWidget {
  const _PaymentRow({
    required this.p,
    required this.t,
    required this.plan,
    required this.payment,
    required this.onTap,
  });

  final Palette p;
  final MoneyStrings t;
  final Installment plan;
  final InstallmentPayment payment;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool paid = plan.paidMonths.contains(payment.month);
    final bool isNext = plan.next()?.month == payment.month;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: isNext ? p.accentBloom : p.rim),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: paid ? p.pos : Colors.transparent,
                shape: BoxShape.circle,
                border: Border.all(color: paid ? p.pos : p.rim, width: 1.5),
              ),
              child: paid
                  ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                // The year is part of the row: a twelve-month plan runs into
                // the next one, and two "5 Jan" rows would read the same.
                '${shortDate(payment.date, ar: t.ar)} '
                '${localizeDigits(payment.month.split('-').first)}',
                style: TextStyle(
                  color: paid ? p.ink2 : p.ink,
                  fontSize: 13.5,
                  fontWeight: paid ? FontWeight.w500 : FontWeight.w600,
                ),
              ),
            ),
            Text(
              formatMoney(payment.amount),
              style: TextStyle(
                color: paid ? p.ink3 : p.ink,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                decoration: paid ? TextDecoration.lineThrough : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
