/// The two faces of an installment plan: the card that sits in the list, and
/// the sheet that makes one. Both are presentational, so a capture can draw
/// them from sample numbers and the real screen draws them from his rows.
library;

import 'package:flutter/material.dart';

import '../data/format.dart';
import '../data/installment.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';

/// One plan in the list: what it costs, how far along it is, and what is next.
class InstallmentCard extends StatelessWidget {
  const InstallmentCard({
    super.key,
    required this.p,
    required this.t,
    required this.plan,
    this.onTap,
  });

  final Palette p;
  final MoneyStrings t;
  final Installment plan;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final int paid = plan.paidCount;
    final double share = plan.count == 0 ? 0 : paid / plan.count;
    final InstallmentPayment? next = plan.next();
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: p.rim),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    plan.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: p.ink, fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  '${formatMoney(plan.total)} ${currencyLabel('EGP', t.ar)}',
                  style: TextStyle(color: p.ink2, fontSize: 13),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: Container(
                height: 8,
                color: p.track,
                child: FractionallySizedBox(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: share.clamp(0.0, 1.0),
                  child: Container(color: p.accentBloom),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Text(
                  '${t.installmentOf(paid, plan.count)} ${t.installmentPaidOf}',
                  style: TextStyle(color: p.ink3, fontSize: 12),
                ),
                const Spacer(),
                Text(
                  next == null
                      ? t.installmentDone
                      : '${t.installmentNext}: ${formatMoney(next.amount)} · ${shortDate(next.date, ar: t.ar)}',
                  style: TextStyle(
                    color: next == null ? p.pos : p.ink2,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The sheet that makes a plan: the total, how many payments, and the month the
/// first one falls in. The schedule under it updates as he types, so the sum is
/// never something he has to work out himself.
class InstallmentSheetBody extends StatefulWidget {
  const InstallmentSheetBody({
    super.key,
    required this.p,
    required this.t,
    this.initialName = '',
    this.initialTotal = 0,
    this.initialCount = 12,
    this.initialFirstMonth = '',
    this.onSave,
  });

  final Palette p;
  final MoneyStrings t;
  final String initialName;
  final double initialTotal;
  final int initialCount;
  final String initialFirstMonth;
  final VoidCallback? onSave;

  @override
  State<InstallmentSheetBody> createState() => _InstallmentSheetBodyState();
}

class _InstallmentSheetBodyState extends State<InstallmentSheetBody> {
  late final TextEditingController _name =
      TextEditingController(text: widget.initialName);
  late final TextEditingController _total = TextEditingController(
    text: widget.initialTotal <= 0 ? '' : formatMoney(widget.initialTotal),
  );
  late int _count = widget.initialCount;
  late String _first = widget.initialFirstMonth.isEmpty
      ? DateTime.now().toIso8601String().substring(0, 7)
      : widget.initialFirstMonth;

  @override
  void dispose() {
    _name.dispose();
    _total.dispose();
    super.dispose();
  }

  double get _totalValue =>
      double.tryParse(toLatinDigits(_total.text).replaceAll(',', '')) ?? 0;

  Installment get _preview => Installment(
        id: 'preview',
        name: _name.text,
        total: _totalValue,
        count: _count,
        firstMonth: _first,
      );

  String _monthLabel(String yyyyMm) {
    final List<String> parts = yyyyMm.split('-');
    if (parts.length != 2) return yyyyMm;
    final int m = int.tryParse(parts[1]) ?? 1;
    const List<String> en = <String>[
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    const List<String> ar = <String>[
      'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
      'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
    ];
    return '${(widget.t.ar ? ar : en)[(m - 1).clamp(0, 11)]} ${parts[0]}';
  }

  void _step(int by) => setState(() => _count = (_count + by).clamp(2, 60));

  @override
  Widget build(BuildContext context) {
    final Palette p = widget.p;
    final MoneyStrings t = widget.t;
    final Installment plan = _preview;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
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
          const SizedBox(height: 18),
          Text(
            t.installmentNew,
            style: TextStyle(color: p.ink, fontSize: 19, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 18),
          _field(p, t, t.installmentName, _name, hint: t.installmentName),
          const SizedBox(height: 12),
          _field(p, t, t.installmentTotal, _total, hint: '0', number: true),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Text(t.installmentCount,
                  style: TextStyle(color: p.ink2, fontSize: 12.5, fontWeight: FontWeight.w600)),
              const Spacer(),
              _stepper(p, t),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Text(t.installmentFirst,
                  style: TextStyle(color: p.ink2, fontSize: 12.5, fontWeight: FontWeight.w600)),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                  color: p.surface2,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.rim),
                ),
                child: Text(
                  _monthLabel(_first),
                  style: TextStyle(color: p.ink, fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _summary(p, t, plan),
          const SizedBox(height: 18),
          Container(
            height: 50,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: kAccent,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              t.save,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(
    Palette p,
    MoneyStrings t,
    String label,
    TextEditingController c, {
    String hint = '',
    bool number = false,
  }) =>
      Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        decoration: BoxDecoration(
          color: p.surface2,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.rim),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(label, style: TextStyle(color: p.ink3, fontSize: 11)),
            const SizedBox(height: 2),
            TextField(
              controller: c,
              keyboardType: number ? TextInputType.number : TextInputType.text,
              style: TextStyle(color: p.ink, fontSize: 16, fontWeight: FontWeight.w600),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                hintText: hint,
                hintStyle: TextStyle(color: p.ink3, fontSize: 16),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
      );

  Widget _stepper(Palette p, MoneyStrings t) {
    Widget button(IconData icon, VoidCallback onTap) => GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: p.surface2,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: p.rim),
            ),
            child: Icon(icon, size: 18, color: p.ink2),
          ),
        );
    return Row(
      children: <Widget>[
        button(Icons.remove_rounded, () => _step(-1)),
        SizedBox(
          width: 46,
          child: Text(
            formatCount(_count),
            textAlign: TextAlign.center,
            style: TextStyle(color: p.ink, fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ),
        button(Icons.add_rounded, () => _step(1)),
      ],
    );
  }

  /// The whole plan, in one card, as he types it: what each payment is, when
  /// the first and last fall, and what is left after the last one.
  Widget _summary(Palette p, MoneyStrings t, Installment plan) {
    final List<InstallmentPayment> rows = plan.schedule;
    final bool ready = plan.total > 0 && rows.isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: p.heroGradient,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            t.installmentPer.toUpperCase(),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.72),
              fontSize: 10.5,
              letterSpacing: 1.1,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            ready ? formatMoney(plan.perPayment) : '—',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 30,
              height: 1.05,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 10),
          if (ready)
            Text(
              '${formatCount(plan.count)} ${t.installmentPayments} · '
              '${_monthLabel(plan.firstMonth)} → ${_monthLabel(plan.lastMonth)}',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 11.5),
            ),
          if (ready) const SizedBox(height: 14),
          if (ready) _strip(p, plan),
        ],
      ),
    );
  }

  /// One mark per payment, in order: the shape of the plan before it exists.
  Widget _strip(Palette p, Installment plan) {
    final List<InstallmentPayment> rows = plan.schedule;
    return Row(
      children: <Widget>[
        for (int i = 0; i < rows.length && i < 24; i++) ...<Widget>[
          Expanded(
            child: Container(
              height: 8,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: i == 0 ? 0.95 : 0.35),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          if (i != rows.length - 1 && i < 23) const SizedBox(width: 3),
        ],
      ],
    );
  }
}
