import 'package:flutter/material.dart';

import '../data/format.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../design/account_state.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';
import 'web_frame.dart';

/// Budgets on a window: one row per category that has a limit, the money spent
/// against it, and the figure left. A limit is set and changed here, through
/// the same save the phone uses, so a budget is one row on the server either
/// way.
class WebBudgets extends StatelessWidget {
  const WebBudgets({super.key, required this.store});

  final MoneyStore store;

  @override
  Widget build(BuildContext context) {
    final MoneyData d = store.data;
    final Palette p = MoneyScope.of(context).palette;
    final MoneyStrings t = MoneyScope.of(context).strings;
    final bool ar = t.ar;
    final bool pending = accountPending(store);

    final List<Category> cats = d.leafCategories;
    final List<MapEntry<Category, double>> withLimit =
        <MapEntry<Category, double>>[
          for (final Category c in cats)
            if ((d.budgets[c.id] ?? 0) > 0) MapEntry<Category, double>(c, d.budgets[c.id]!),
        ]..sort(
          (MapEntry<Category, double> a, MapEntry<Category, double> b) =>
              b.value.compareTo(a.value),
        );
    final List<Category> withoutLimit = <Category>[
      for (final Category c in cats)
        if ((d.budgets[c.id] ?? 0) <= 0) c,
    ];

    double spentOn(String id) {
      double v = 0;
      for (final Entry e in d.monthEntries) {
        if (e.categoryId == id && !e.isIncome) v += e.amount;
      }
      return v;
    }

    Future<void> edit(Category c) async {
      final double? next = await showDialog<double>(
        context: context,
        builder: (BuildContext ctx) => _LimitDialog(
          p: p,
          t: t,
          ar: ar,
          cat: c,
          initial: d.budgets[c.id] ?? 0,
        ),
      );
      if (next == null) return;
      final Map<String, double> budgets = Map<String, double>.from(d.budgets);
      if (next <= 0) {
        budgets.remove(c.id);
      } else {
        budgets[c.id] = next;
      }
      await store.saveBudgets(budgets);
    }

    return WebPage(
      monthLabel: periodLabel(d.month, d.settings.monthStart, ar: ar),
      onPrev: () => store.shiftMonth(-1),
      onNext: () => store.shiftMonth(1),
      title: t.budgets,
      subtitle: t.editBudgets,
      children: <Widget>[
        if (pending)
          WebCard(title: t.budgets, child: WebNote(t.loading))
        else ...<Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: _Figure(
                  label: t.budgets,
                  value: formatMoney(d.budgetTotal),
                  color: p.ink,
                  p: p,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Figure(
                  label: t.spent,
                  value: formatMoney(d.budgetSpent),
                  color: p.neg,
                  p: p,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Figure(
                  label: t.leftInCat,
                  value: formatMoney(d.budgetTotal - d.budgetSpent),
                  color: d.budgetSpent > d.budgetTotal ? p.neg : p.pos,
                  p: p,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (withLimit.isEmpty)
            WebCard(title: t.budgets, child: WebNote(t.budgetsEmpty))
          else
            WebPanel(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  for (int i = 0; i < withLimit.length; i++)
                    _BudgetRow(
                      cat: withLimit[i].key,
                      limit: withLimit[i].value,
                      spent: spentOn(withLimit[i].key.id),
                      color: categoryColor(withLimit[i].key.id),
                      p: p,
                      t: t,
                      ar: ar,
                      showTop: i > 0,
                      onEdit: () => edit(withLimit[i].key),
                    ),
                ],
              ),
            ),
          if (withoutLimit.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            WebCard(
              title: t.addBudget,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final Category c in withoutLimit)
                    _AddChip(
                      label: c.name(ar),
                      color: categoryColor(c.id),
                      p: p,
                      onTap: () => edit(c),
                    ),
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }
}

class _BudgetRow extends StatelessWidget {
  const _BudgetRow({
    required this.cat,
    required this.limit,
    required this.spent,
    required this.color,
    required this.p,
    required this.t,
    required this.ar,
    required this.showTop,
    required this.onEdit,
  });

  final Category cat;
  final double limit;
  final double spent;
  final Color color;
  final Palette p;
  final MoneyStrings t;
  final bool ar;
  final bool showTop;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final bool over = spent > limit;
    final double share = limit <= 0 ? 0 : (spent / limit).clamp(0, 1);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: showTop ? Border(top: BorderSide(color: p.rim)) : null,
      ),
      child: Row(
        children: <Widget>[
          Container(width: 9, height: 9, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: Text(
              cat.name(ar),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: MoneyText.base(p, size: 13.5, w: FontWeight.w600, height: 1.2, tracking: 0),
            ),
          ),
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(
                      '${formatMoney(spent)} / ${formatMoney(limit)}',
                      style: MoneyText.base(p, size: 11.5, color: p.ink3, height: 1.2, tracking: 0),
                    ),
                    const Spacer(),
                    Text(
                      over
                          ? '${t.overBy} ${formatMoney(spent - limit)}'
                          : '${formatMoney(limit - spent)} ${t.leftInCat}',
                      style: MoneyText.base(
                        p,
                        size: 11.5,
                        w: FontWeight.w600,
                        color: over ? p.neg : p.ink3,
                        height: 1.2,
                        tracking: 0,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: share,
                    minHeight: 6,
                    backgroundColor: p.track,
                    valueColor: AlwaysStoppedAnimation<Color>(over ? p.neg : color),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          GestureDetector(
            onTap: onEdit,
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
                t.editBudgets,
                style: MoneyText.base(p, size: 11.5, w: FontWeight.w600, color: p.ink2, height: 1.2, tracking: 0),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AddChip extends StatelessWidget {
  const _AddChip({
    required this.label,
    required this.color,
    required this.p,
    required this.onTap,
  });

  final String label;
  final Color color;
  final Palette p;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.add_rounded, size: 14, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: MoneyText.base(p, size: 12, w: FontWeight.w600, color: color, height: 1.2, tracking: 0),
            ),
          ],
        ),
      ),
    );
  }
}

class _LimitDialog extends StatefulWidget {
  const _LimitDialog({
    required this.p,
    required this.t,
    required this.ar,
    required this.cat,
    required this.initial,
  });

  final Palette p;
  final MoneyStrings t;
  final bool ar;
  final Category cat;
  final double initial;

  @override
  State<_LimitDialog> createState() => _LimitDialogState();
}

class _LimitDialogState extends State<_LimitDialog> {
  late final TextEditingController _c = TextEditingController(
    text: widget.initial > 0 ? formatMoneyRaw(widget.initial) : '',
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double get _value =>
      double.tryParse(toLatinDigits(_c.text).replaceAll(',', '').trim()) ?? 0;

  @override
  Widget build(BuildContext context) {
    final Palette p = widget.p;
    return Directionality(
      textDirection: widget.ar ? TextDirection.rtl : TextDirection.ltr,
      child: Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          width: 360,
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(Radii.panel),
            border: Border.all(color: p.ring),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                widget.cat.name(widget.ar),
                style: MoneyText.base(p, size: 15, w: FontWeight.w600, height: 1.2, tracking: 0),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _c,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: MoneyText.base(p, size: 18, w: FontWeight.w600, height: 1.2, tracking: 0),
                decoration: InputDecoration(
                  hintText: widget.t.noLimit,
                  filled: true,
                  fillColor: p.surface2,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: p.ring),
                  ),
                ),
                onSubmitted: (String _) =>
                    Navigator.of(context).pop(_value),
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Expanded(
                    child: GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        height: 42,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: p.ring),
                        ),
                        child: Text(
                          widget.t.cancel,
                          style: MoneyText.base(p, size: 12.5, w: FontWeight.w600, color: p.ink2, height: 1.2, tracking: 0),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => Navigator.of(context).pop(_value),
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        height: 42,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: kAccent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          widget.t.save,
                          style: MoneyText.base(p, size: 12.5, w: FontWeight.w600, color: Colors.white, height: 1.2, tracking: 0),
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
            style: MoneyText.base(p, size: 10.5, w: FontWeight.w600, color: p.ink3, height: 1.2, tracking: 0.08),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: MoneyText.base(p, size: 19, w: FontWeight.w600, color: color, height: 1.15, tracking: -0.01),
          ),
        ],
      ),
    );
  }
}
