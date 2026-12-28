import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/format.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../design/account_state.dart';
import '../design/components.dart';
import '../design/motion.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../review.dart';

/// Budgets, in the approved B language.
///
/// A budget per category, and a budget carries to every month until it is
/// changed, so there is no month control here. The hero is the whole plan: how
/// much is left across the categories that have a limit, and what has gone.
/// Edit turns the same rows into inputs, which is how the live app does it.
class BudgetScreen extends StatefulWidget {
  const BudgetScreen({super.key, required this.store});

  final MoneyStore store;

  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen> {
  bool _editing = false;
  String _search = '';
  final Map<String, TextEditingController> _draft =
      <String, TextEditingController>{};

  /// The categories that can carry a limit: the leaves of the tree, in his
  /// order. A parent is a heading here, never a row with a limit of its own -
  /// which is what made Transport and its own Taxi child both show 900.
  ///
  /// This used to be built by walking the main categories and taking their
  /// children, so a sub-category whose parent was missing from the list was
  /// dropped and the whole screen could come up empty under a live header.
  /// Every leaf is here whatever its parent looks like.
  List<Category> get _cats => widget.store.data.leafCategories;

  /// The limit for one category as the screen should read it right now: what he
  /// has typed while editing, what is stored otherwise. The header, the group
  /// heads and the rows all read this one function, so they cannot disagree
  /// with each other or lag behind his typing.
  double _limitOf(String id) {
    if (_editing) {
      final TextEditingController? c = _draft[id];
      if (c != null) {
        final double? v = double.tryParse(
          toLatinDigits(c.text.trim()).replaceAll(',', ''),
        );
        return v == null || v < 0 ? 0 : v;
      }
    }
    return widget.store.data.budgets[id] ?? 0;
  }

  double _spentFor(String id) {
    double spent = 0;
    for (final Entry e in widget.store.data.monthEntries) {
      if (e.categoryId == id && !e.isIncome) spent += e.amount;
    }
    return spent;
  }

  void _startEdit() {
    _draft.clear();
    for (final Category c in _cats) {
      final double v = widget.store.data.budgets[c.id] ?? 0;
      final TextEditingController ctl = TextEditingController(
        text: v > 0 ? formatMoneyRaw(v) : '',
      );
      // The header and the group heads follow his typing, not only the save:
      // stale totals while he types is exactly what he read as a bug.
      ctl.addListener(() {
        if (mounted && _editing) setState(() {});
      });
      _draft[c.id] = ctl;
    }
    setState(() {
      _editing = true;
      _search = '';
    });
  }

  Future<void> _save() async {
    final Map<String, double> next = <String, double>{};
    _draft.forEach((String id, TextEditingController c) {
      final double? v = double.tryParse(
        toLatinDigits(c.text.trim()).replaceAll(',', ''),
      );
      if (v != null && v > 0) next[id] = v;
    });
    await widget.store.saveBudgets(next);
    if (mounted) setState(() => _editing = false);
  }

  void _cancel() {
    setState(() {
      _editing = false;
      _search = '';
    });
  }

  @override
  void initState() {
    super.initState();
    if (reviewBudgetEdit) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _startEdit();
      });
    }
  }

  @override
  void dispose() {
    for (final TextEditingController c in _draft.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// The limit and the spend of one main category over the rows on screen.
  double _groupRatio(MoneyData d, String mainId) {
    double limit = 0;
    double spent = 0;
    for (final Category c in _cats) {
      if (c.group != mainId) continue;
      final double l = _limitOf(c.id);
      if (l <= 0) continue;
      limit += l;
      spent += _spentFor(c.id);
    }
    return limit <= 0 ? 0 : spent / limit;
  }

  /// One row per sub-category, under a heading naming the main category it
  /// belongs to, so 90-odd possible rows read as fifteen groups.
  List<Widget> _budgetRows(
    MoneyData d,
    Palette p,
    MoneyStrings t,
    bool ar,
    List<Category> list,
  ) {
    final List<Widget> rows = <Widget>[];
    String last = '';
    for (final Category c in list) {
      if (c.group != last) {
        last = c.group;
        final Category? main = d.categoryOf(c.group);
        if (main != null) {
          double limit = 0;
          double spent = 0;
          int carrying = 0;
          for (final Category k in list) {
            if (k.group != c.group) continue;
            final double l = _limitOf(k.id);
            if (l > 0) carrying++;
            limit += l;
            spent += _spentFor(k.id);
          }
          // A group whose only limited child carries the whole amount would
          // print that child's own figures a second time above it - the same
          // number twice on one screen. The heading then names the group and
          // the money is said once, on the row.
          final bool repeats = carrying <= 1;
          rows.add(
            _GroupHead(
              main: main,
              spent: repeats ? 0 : spent,
              limit: repeats ? 0 : limit,
              p: p,
              t: t,
              ar: ar,
            ),
          );
        }
      }
      rows.add(
        _editing
            ? _EditRow(
                category: c,
                controller: _draft[c.id]!,
                p: p,
                t: t,
                ar: ar,
              )
            : _BudgetRow(
                category: c,
                spent: _spentFor(c.id),
                limit: _limitOf(c.id),
                p: p,
                t: t,
                ar: ar,
              ),
      );
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final MoneyScope scope = MoneyScope.of(context);
    final Palette p = scope.palette;
    final MoneyStrings t = scope.strings;
    final MoneyData d = widget.store.data;
    final bool ar = t.ar;

    final List<Category> cats = _cats;
    final List<Category> shown = _editing && _search.trim().isNotEmpty
        ? cats
              .where(
                (Category c) => c
                    .name(ar)
                    .toLowerCase()
                    .contains(_search.trim().toLowerCase()),
              )
              .toList()
        : cats;

    // Out of edit mode the list is the categories that actually carry a limit,
    // closest to the limit first, the way the live app orders them.
    double ratioOf(Category c) =>
        _spentFor(c.id) / ((_limitOf(c.id) == 0 ? 1 : _limitOf(c.id)));
    final List<Category> budgeted =
        cats.where((Category c) => (_limitOf(c.id)) > 0).toList()
          ..sort((Category a, Category b) {
            // Groups first, so each main category keeps its rows together: the
            // group closest to its limit leads, then the rows inside it.
            final double ga = _groupRatio(d, a.group);
            final double gb = _groupRatio(d, b.group);
            final int byGroup = gb.compareTo(ga);
            if (byGroup != 0) return byGroup;
            if (a.group != b.group) return a.group.compareTo(b.group);
            final int byRatio = ratioOf(b).compareTo(ratioOf(a));
            return byRatio != 0
                ? byRatio
                : _spentFor(b.id).compareTo(_spentFor(a.id));
          });

    double total = 0;
    double spentInBudgeted = 0;
    for (final Category c in cats) {
      final double limit = _limitOf(c.id);
      if (limit <= 0) continue;
      total += limit;
      spentInBudgeted += _spentFor(c.id);
    }
    final double left = total - spentInBudgeted;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.only(bottom: Space.dockBand + bottomInset(context)),
      children: <Widget>[
        TopBar(
          title: t.budgets,
          subtitle: t.subBudgets,
          actions: <Widget>[const ProfileButton()],
        ),
        const SizedBox(height: 4),
        // Before the account answers, a shape instead of "nothing budgeted":
        // the empty page would be a statement about his data, and the read has
        // not come back yet.
        if (accountPending(widget.store) && total == 0)
          AccountPending(
            store: widget.store,
            p: p,
            t: t,
            kind: SkeletonKind.budgets,
          ),
        if (total > 0)
          _BudgetHero(
            label: left < 0 ? t.overBy : t.leftToSpend,
            value: formatMoney(left.abs()),
            valueNumber: left.abs(),
            // The currency the figures are actually in, not a fixed EGP: a
            // display setting of USD used to leave every one of these labelled
            // in pounds.
            currency: currencyLabel(d.moneyCurrency, ar),
            ratio: total <= 0 ? 0 : spentInBudgeted / total,
            budgetedLabel: t.budgeted,
            budgetedValue:
                '${formatMoney(total)} ${currencyLabel(d.moneyCurrency, ar)}',
            spentLabel: t.spent,
            spentValue:
                '${formatMoney(spentInBudgeted)} ${currencyLabel(d.moneyCurrency, ar)}',
            negative: left < 0,
            ar: ar,
          ),
        // A budget is one currency. Spending in another one under a budgeted
        // category is named here rather than silently missing from the spend.
        if (total > 0 && d.budgetSpendInOtherCurrencies.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.page, 0, Space.page, 12),
            child: Text(
              t.budgetOtherCurrency(
                <String>[
                  for (final MapEntry<String, double> o
                      in d.budgetSpendInOtherCurrencies)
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
          padding: const EdgeInsets.fromLTRB(Space.page, 10, Space.page, 0),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  t.budgetTitle.toUpperCase(),
                  style: MoneyText.label(p),
                ),
              ),
              if (_editing) ...<Widget>[
                GestureDetector(
                  onTap: _cancel,
                  child: Text(
                    t.cancel,
                    style: MoneyText.base(
                      p,
                      size: 12.5,
                      w: FontWeight.w600,
                      color: p.ink3,
                      height: 1.2,
                      tracking: 0,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                GestureDetector(
                  onTap: _save,
                  child: Text(
                    t.saveBudgets,
                    style: MoneyText.base(
                      p,
                      size: 12.5,
                      w: FontWeight.w700,
                      color: p.accentText,
                      height: 1.2,
                      tracking: 0,
                    ),
                  ),
                ),
              ] else
                // A real target: a word with no padding and no button semantics
                // is a control that answers to nothing.
                Semantics(
                  button: true,
                  label: t.editBudgets,
                  // The label is the whole story: without this the inner word
                  // is read a second time and the button announces twice.
                  excludeSemantics: true,
                  child: GestureDetector(
                    onTap: _startEdit,
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      child: Text(t.editBudgets, style: MoneyText.link(p)),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.page, 8, Space.page, 0),
          child: Text(
            t.budgetsHint,
            style: MoneyText.base(
              p,
              size: 12,
              color: p.ink3,
              height: 1.45,
              tracking: 0,
            ),
          ),
        ),
        if (total <= 0 && !_editing)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.page, 14, Space.page, 0),
            child: GestureDetector(
              onTap: _startEdit,
              behavior: HitTestBehavior.opaque,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
                decoration: BoxDecoration(
                  color: p.surface2,
                  // The same radius as every other card; it was a capsule.
                  borderRadius: BorderRadius.circular(Radii.panel),
                  border: Border.all(color: p.ring),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    FadeIn(
                      child: Text(
                        t.budgetsEmpty,
                        style: MoneyText.base(
                          p,
                          size: 12.5,
                          color: p.ink2,
                          height: 1.45,
                          tracking: 0,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // A button the size of its words, inside the card's own
                    // padding, not a banner across the whole card.
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Container(
                        height: 40,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: kAccent,
                          borderRadius: BorderRadius.circular(Radii.chip),
                        ),
                        child: Text(
                          t.addBudget,
                          style: MoneyText.base(
                            p,
                            size: 13,
                            w: FontWeight.w700,
                            color: Colors.white,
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
          ),
        if (_editing)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.page, 12, Space.page, 0),
            child: TextField(
              onChanged: (String v) => setState(() => _search = v),
              style: MoneyText.base(
                p,
                size: 13.5,
                w: FontWeight.w500,
                height: 1.3,
                tracking: 0,
              ),
              decoration: InputDecoration(
                isDense: true,
                hintText: t.budgetSearch,
                hintStyle: MoneyText.base(
                  p,
                  size: 13,
                  color: p.ink3,
                  height: 1.3,
                  tracking: 0,
                ),
                prefixIcon: Icon(Icons.search_rounded, size: 18, color: p.ink3),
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
          ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.page),
          child: Column(
            children: _budgetRows(d, p, t, ar, _editing ? shown : budgeted),
          ),
        ),
      ],
    );
  }
}

class _BudgetHero extends StatelessWidget {
  const _BudgetHero({
    required this.label,
    required this.value,
    required this.valueNumber,
    required this.currency,
    required this.ratio,
    required this.budgetedLabel,
    required this.budgetedValue,
    required this.spentLabel,
    required this.spentValue,
    required this.negative,
    required this.ar,
  });

  final String label;
  final String value;
  final double valueNumber;
  final String currency;
  final double ratio;
  final String budgetedLabel;
  final String budgetedValue;
  final String spentLabel;
  final String spentValue;
  final bool negative;
  final bool ar;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    return Container(
      margin: const EdgeInsets.fromLTRB(Space.page, 0, Space.page, 14),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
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
            ar ? label : label.toUpperCase(),
            style: MoneyText.heroLabel(p, color: Colors.white),
          ),
          const SizedBox(height: 8),
          DisplayScale(
            child: Row(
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
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              height: 6,
              width: double.infinity,
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: ColoredBox(
                      color: Colors.white.withValues(alpha: 0.22),
                    ),
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FractionallySizedBox(
                      widthFactor: ratio.clamp(0.0, 1.0),
                      heightFactor: 1,
                      child: ColoredBox(color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          ReflowRow(
            children: <Widget>[
              Wrap(
                alignment: WrapAlignment.start,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 2,
                children: <Widget>[
              Text(
                budgetedLabel,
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
                  budgetedValue,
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
              Wrap(
                alignment: WrapAlignment.start,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 2,
                children: <Widget>[
              Text(
                spentLabel,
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
                  spentValue,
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
        ],
      ),
    );
  }
}

/// A main category's heading over its sub-category rows: its own mark and name,
/// and what its limits add up to.
class _GroupHead extends StatelessWidget {
  const _GroupHead({
    required this.main,
    required this.spent,
    required this.limit,
    required this.p,
    required this.t,
    required this.ar,
  });

  final Category main;
  final double spent;
  final double limit;
  final Palette p;
  final MoneyStrings t;
  final bool ar;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                categoryIcon(
                  main.icon.isNotEmpty ? main.icon : main.id,
                  categoryId: main.id,
                ),
                size: 15,
                color: categoryColor(main.id),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  main.name(ar),
                  style: MoneyText.base(
                    p,
                    size: 11,
                    w: FontWeight.w700,
                    color: p.ink3,
                    height: 1.2,
                    tracking: ar ? 0 : 0.06,
                  ),
                ),
              ),
              if (limit > 0)
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        formatMoney(spent),
                        style: MoneyText.base(
                          p,
                          size: 11.5,
                          w: FontWeight.w600,
                          color: p.ink3,
                          height: 1.2,
                          tracking: 0,
                        ),
                      ),
                      Text(
                        ' ${t.ofLabel} ',
                        style: MoneyText.base(
                          p,
                          size: 11,
                          color: p.ink3,
                          height: 1.2,
                          tracking: 0,
                        ),
                      ),
                      Text(
                        formatMoney(limit),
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
                ),
            ],
          ),
          // The group gets the same track, fill and foot line its children have,
          // so the two levels of the tree read the same way.
          if (limit > 0) ...<Widget>[
            const SizedBox(height: 8),
            Bar(value: limit <= 0 ? 0 : spent / limit, height: 6),
            const SizedBox(height: 6),
            Text(
              (limit - spent) < 0
                  ? '${t.overBy} ${formatMoney((limit - spent).abs())}'
                  : (limit - spent) == 0
                  ? t.atLimit
                  : '${formatMoney(limit - spent)} ${t.leftInCat}',
              style: MoneyText.base(
                p,
                size: 11,
                color: (limit - spent) < 0 ? p.neg : p.ink3,
                height: 1.2,
                tracking: 0,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BudgetRow extends StatelessWidget {
  const _BudgetRow({
    required this.category,
    required this.spent,
    required this.limit,
    required this.p,
    required this.t,
    required this.ar,
  });

  final Category category;
  final double spent;
  final double limit;
  final Palette p;
  final MoneyStrings t;
  final bool ar;

  @override
  Widget build(BuildContext context) {
    final double ratio = limit <= 0 ? 0 : spent / limit;
    final double left = limit - spent;
    final Color footColor = limit > 0 && left < 0
        ? p.neg
        : (limit > 0 && ratio >= 0.8 ? p.warn : p.ink3);
    final String foot = limit <= 0
        ? '${t.noLimit} · ${formatMoney(spent)}'
        : left < 0
        ? '${t.overBy} ${formatMoney(left.abs())}'
        : left == 0
        ? t.atLimit
        : ratio >= 0.8
        ? '${t.closeToLimit} · ${formatMoney(left)} ${t.leftInCat}'
        : '${formatMoney(left)} ${t.leftInCat}';

    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: p.ring)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                categoryIcon(
                  category.icon.isNotEmpty ? category.icon : category.id,
                  categoryId: category.id,
                ),
                size: 14,
                color: categoryColor(category.id),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  category.name(ar),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MoneyText.base(
                    p,
                    size: 13,
                    w: FontWeight.w600,
                    height: 1.25,
                    tracking: -0.01,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Reads in the sentence's own direction, so Arabic puts the
              // spent figure on the right of "of" and the limit on its left.
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    formatMoney(spent),
                    style: MoneyText.base(
                      p,
                      size: 12.5,
                      w: FontWeight.w600,
                      height: 1.2,
                      tracking: 0,
                    ),
                  ),
                  if (limit > 0) ...<Widget>[
                    Text(
                      ' ${t.ofLabel} ',
                      style: MoneyText.base(
                        p,
                        size: 12,
                        color: p.ink3,
                        height: 1.2,
                        tracking: 0,
                      ),
                    ),
                    Text(
                      formatMoney(limit),
                      style: MoneyText.base(
                        p,
                        size: 12.5,
                        w: FontWeight.w500,
                        color: p.ink3,
                        height: 1.2,
                        tracking: 0,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
          if (limit > 0) ...<Widget>[
            const SizedBox(height: 8),
            Bar(value: ratio, height: 5, fill: ratio >= 0.8 ? p.warn : kAccent),
          ],
          const SizedBox(height: 6),
          Text(
            foot,
            style: MoneyText.base(
              p,
              size: 11.5,
              w: FontWeight.w500,
              color: footColor,
              height: 1.2,
              tracking: 0,
            ),
          ),
        ],
      ),
    );
  }
}

class _EditRow extends StatelessWidget {
  const _EditRow({
    required this.category,
    required this.controller,
    required this.p,
    required this.t,
    required this.ar,
  });

  final Category category;
  final TextEditingController controller;
  final Palette p;
  final MoneyStrings t;
  final bool ar;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: p.ring)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              category.name(ar),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: MoneyText.base(
                p,
                size: 13,
                w: FontWeight.w600,
                height: 1.25,
                tracking: -0.01,
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 116,
            child: Directionality(
              // The box holds a number: keep it LTR and hard against the right
              // edge in both languages, so Arabic does not leave the figure
              // stranded on the far side of the row.
              textDirection: TextDirection.ltr,
              child: TextField(
                controller: controller,
                textAlign: TextAlign.right,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
                style: MoneyText.base(
                  p,
                  size: 13,
                  w: FontWeight.w600,
                  height: 1.3,
                  tracking: 0,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: t.noBudget,
                  hintStyle: MoneyText.base(
                    p,
                    size: 12,
                    color: p.ink3,
                    height: 1.3,
                    tracking: 0,
                  ),
                  filled: true,
                  fillColor: p.surface2,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 9,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: p.ring),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: p.ring),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: kAccent, width: 1.4),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
