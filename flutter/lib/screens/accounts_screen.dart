import 'package:flutter/material.dart';
import '../design/motion.dart';
import 'package:flutter/services.dart';
import '../data/format.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../design/components.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';
import '../review.dart';
import 'entry_page.dart';
import 'settings_page.dart';

/// Accounts, in the approved B language.
///
/// The hero is what every account adds up to, opening balances included. Each
/// row is one account: what kind it is, what it opened with, and what it holds
/// now. Tapping a row opens it for editing; Add account opens a blank one.
class AccountsScreen extends StatefulWidget {
  const AccountsScreen({super.key, required this.store});

  final MoneyStore store;

  @override
  State<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends State<AccountsScreen> {
  MoneyData get _d => widget.store.data;

  @override
  void initState() {
    super.initState();
    if (reviewAccountSheet) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openAccount(null);
      });
    }
    if (reviewGoalSheet.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openGoal(null);
      });
    }
  }

  /// Opening balance, plus everything logged against the account, transfers
  /// included, which is the current balance the live app shows.
  double _balanceFor(Account a) {
    double v = a.opening;
    for (final Entry e in _d.entries) {
      if (e.type == 'in' && e.accountId == a.id) v += e.amount;
      if (e.type == 'out' && e.accountId == a.id) v -= e.amount;
      if (e.type == 'xfer') {
        if (e.accountId == a.id) v -= e.amount;
        if (e.toAccountId == a.id) v += e.amount;
      }
    }
    return v;
  }

  Future<void> _openAccount(Account? account) async {
    final MoneyScope scope = MoneyScope.of(context);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      sheetAnimationStyle: kSheetStyle,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) => _AccountSheet(
        store: widget.store,
        account: account,
        p: scope.palette,
        t: scope.strings,
        ar: scope.strings.ar,
      ),
    );
  }

  Future<void> _openGoal(Goal? goal) async {
    final MoneyScope scope = MoneyScope.of(context);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      sheetAnimationStyle: kSheetStyle,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) => _GoalSheet(
        store: widget.store,
        goal: goal,
        p: scope.palette,
        t: scope.strings,
        ar: scope.strings.ar,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final MoneyScope scope = MoneyScope.of(context);
    final Palette p = scope.palette;
    final MoneyStrings t = scope.strings;
    final bool ar = t.ar;

    final List<Account> accounts = _d.accounts;
    double total = 0;
    for (final Account a in accounts) {
      total += _balanceFor(a);
    }

    return ListView(
      padding: EdgeInsets.only(bottom: 176 + bottomInset(context)),
      children: <Widget>[
        TopBar(title: t.accounts, subtitle: t.subAccounts, actions: <Widget>[SettingsButton(store: widget.store)]),
        const SizedBox(height: 4),
        _AccountsHero(
          label: t.totalAcross,
          value: formatMoney(total),
          currency: t.currency,
          note: t.accountsHint,
          negative: total < 0,
          ar: ar,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.page, 6, Space.page, 0),
          child: Row(
            children: <Widget>[
              Expanded(child: Text(t.accounts.toUpperCase(), style: MoneyText.label(p))),
              GestureDetector(
                onTap: () => _openAccount(null),
                child: Text(t.addAccount, style: MoneyText.link(p)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        if (accounts.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.page, 10, Space.page, 0),
            child: Text(t.noAccounts, style: MoneyText.base(p, size: 12.5, color: p.ink3, height: 1.4, tracking: 0)),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.page),
            child: Column(
              children: <Widget>[
                for (final Account a in accounts)
                  _AccountRow(
                    account: a,
                    kindLabel: _kindLabel(t, a.kind),
                    icon: _kindIcon(a.kind),
                    balance: _balanceFor(a),
                    p: p,
                    t: t,
                    ar: ar,
                    onTap: () => _openAccount(a),
                  ),
              ],
            ),
          ),
        if (accounts.length > 1)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.page, 16, Space.page, 0),
            child: GestureDetector(
              onTap: () => showEntryPage(context, store: widget.store, type: 'xfer'),
              child: Container(
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: p.surface2, borderRadius: BorderRadius.circular(14), border: Border.all(color: p.ring)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(Icons.swap_horiz_rounded, size: 18, color: p.ink2),
                    const SizedBox(width: 8),
                    Text(t.transfer, style: MoneyText.base(p, size: 13.5, w: FontWeight.w600, color: p.ink2, height: 1.2, tracking: 0)),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 22),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.page),
          child: Row(
            children: <Widget>[
              Expanded(child: Text(t.goal.toUpperCase(), style: MoneyText.label(p))),
              GestureDetector(
                onTap: () => _openGoal(null),
                child: Text(t.addGoal, style: MoneyText.link(p)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        if (_d.goals.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.page, 10, Space.page, 0),
            child: Text(t.noGoals, style: MoneyText.base(p, size: 12.5, color: p.ink3, height: 1.4, tracking: 0)),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.page),
            child: Column(
              children: <Widget>[
                for (final Goal g in _d.goals)
                  _GoalRow(goal: g, p: p, t: t, ar: ar, onTap: () => _openGoal(g)),
              ],
            ),
          ),
      ],
    );
  }
}

String _kindLabel(MoneyStrings t, String kind) {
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

IconData _kindIcon(String kind) {
  switch (kind) {
    case 'bank':
      return Icons.account_balance_rounded;
    case 'wallet':
      return Icons.smartphone_rounded;
    case 'card':
      return Icons.credit_card_rounded;
    default:
      return Icons.payments_rounded;
  }
}

class _AccountsHero extends StatelessWidget {
  const _AccountsHero({
    required this.label,
    required this.value,
    required this.currency,
    required this.note,
    required this.negative,
    required this.ar,
  });

  final String label;
  final String value;
  final String currency;
  final String note;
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
        border: p.bright ? null : Border.all(color: Colors.white.withValues(alpha: 0.10)),
        boxShadow: <BoxShadow>[
          BoxShadow(color: p.heroShadow, blurRadius: 40, spreadRadius: -18, offset: const Offset(0, 18)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(ar ? label : label.toUpperCase(), style: MoneyText.heroLabel(p, color: Colors.white)),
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
                    child: Text(
                      value,
                      style: MoneyText.base(p, size: 34, w: FontWeight.w700, color: Colors.white, height: 1.05, tracking: -0.02),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(currency, style: MoneyText.base(p, size: 13, w: FontWeight.w600, color: Colors.white.withValues(alpha: 0.8), height: 1.1, tracking: 0.02)),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            note,
            style: MoneyText.base(p, size: 11.5, w: FontWeight.w500, color: Colors.white.withValues(alpha: 0.82), height: 1.35, tracking: 0),
          ),
        ],
      ),
    );
  }
}

class _AccountRow extends StatelessWidget {
  const _AccountRow({
    required this.account,
    required this.kindLabel,
    required this.icon,
    required this.balance,
    required this.p,
    required this.t,
    required this.ar,
    required this.onTap,
  });

  final Account account;
  final String kindLabel;
  final IconData icon;
  final double balance;
  final Palette p;
  final MoneyStrings t;
  final bool ar;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: p.ring))),
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: <Widget>[
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: p.surface2, borderRadius: BorderRadius.circular(12), border: Border.all(color: p.ring)),
              child: Icon(icon, size: 19, color: p.ink2),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    account.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MoneyText.base(p, size: 14, w: FontWeight.w600, height: 1.25, tracking: -0.01),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '$kindLabel · ${t.openingBalance} ${formatMoney(account.opening)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MoneyText.base(p, size: 11.5, w: FontWeight.w500, color: p.ink3, height: 1.2, tracking: 0),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                formatMoney(balance),
                style: MoneyText.base(p, size: 14, w: FontWeight.w700, color: balance < 0 ? p.neg : p.ink, height: 1.2, tracking: 0),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountSheet extends StatefulWidget {
  const _AccountSheet({required this.store, required this.account, required this.p, required this.t, required this.ar});

  final MoneyStore store;
  final Account? account;
  final Palette p;
  final MoneyStrings t;
  final bool ar;

  @override
  State<_AccountSheet> createState() => _AccountSheetState();
}

class _AccountSheetState extends State<_AccountSheet> {
  late final TextEditingController _name = TextEditingController(text: widget.account?.name ?? '');
  late final TextEditingController _opening = TextEditingController(
    text: widget.account == null || widget.account!.opening == 0 ? '' : formatMoney(widget.account!.opening),
  );
  late String _kind = widget.account?.kind ?? 'cash';
  String _error = '';

  @override
  void dispose() {
    _name.dispose();
    _opening.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final String name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = widget.t.errAccountName);
      return;
    }
    final String raw = _opening.text.trim().replaceAll(',', '');
    final double opening = raw.isEmpty ? 0 : (double.tryParse(raw) ?? double.nan);
    if (opening.isNaN) {
      setState(() => _error = widget.t.errAmount);
      return;
    }
    await widget.store.saveAccount(Account(
      id: widget.account?.id ?? widget.store.nextAccountId(),
      name: name,
      kind: _kind,
      opening: opening,
    ));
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
                  decoration: BoxDecoration(color: p.ring, borderRadius: BorderRadius.circular(999)),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                widget.account == null ? t.addAccount : t.editAccount,
                style: MoneyText.base(p, size: 17, w: FontWeight.w700, height: 1.2, tracking: -0.01),
              ),
              const SizedBox(height: 16),
              _field(p, t.accountName, _name, TextInputType.text, t.accountNamePlaceholder),
              const SizedBox(height: 14),
              Text(t.accountKind.toUpperCase(), style: MoneyText.label(p)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final String k in <String>['cash', 'bank', 'wallet', 'card'])
                    _kindChip(p, _kindLabel(t, k), _kind == k, () => setState(() => _kind = k)),
                ],
              ),
              const SizedBox(height: 14),
              _field(p, t.openingBalance, _opening, const TextInputType.numberWithOptions(decimal: true), '0'),
              if (_error.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                Text(_error, style: MoneyText.base(p, size: 12, w: FontWeight.w500, color: p.neg, height: 1.3, tracking: 0)),
              ],
              const SizedBox(height: 18),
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
                        child: Text(t.cancel, style: MoneyText.base(p, size: 13.5, w: FontWeight.w600, color: p.ink2, height: 1.2, tracking: 0)),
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
                        decoration: BoxDecoration(color: kAccent, borderRadius: BorderRadius.circular(14)),
                        child: Text(t.save, style: MoneyText.base(p, size: 13.5, w: FontWeight.w700, color: Colors.white, height: 1.2, tracking: 0)),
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

  Widget _kindChip(Palette p, String label, bool on, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        decoration: BoxDecoration(
          color: on ? kAccent.withValues(alpha: 0.18) : p.surface2,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: on ? kAccent : p.ring),
        ),
        child: Text(
          label,
          style: MoneyText.base(p, size: 12.5, w: on ? FontWeight.w700 : FontWeight.w600, color: on ? p.accentText : p.ink2, height: 1.2, tracking: 0),
        ),
      ),
    );
  }

  Widget _field(Palette p, String label, TextEditingController c, TextInputType type, String hint) {
    final bool numeric = type == TextInputType.number || type == const TextInputType.numberWithOptions(decimal: true);
    final bool ar = widget.t.ar;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label.toUpperCase(), style: MoneyText.label(p)),
        const SizedBox(height: 6),
        Directionality(
          textDirection: numeric ? TextDirection.ltr : (ar ? TextDirection.rtl : TextDirection.ltr),
          child: Stack(
            children: <Widget>[
              TextField(
                controller: c,
                keyboardType: type,
                textDirection: numeric ? TextDirection.ltr : (ar ? TextDirection.rtl : TextDirection.ltr),
                textAlign: numeric || ar ? TextAlign.right : TextAlign.left,
                inputFormatters: numeric ? <TextInputFormatter>[FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))] : null,
                style: MoneyText.base(p, size: 14, w: FontWeight.w600, height: 1.3, tracking: 0),
                decoration: InputDecoration(
                  isDense: true,
                  counterText: '',
                  filled: true,
                  fillColor: p.surface2,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: p.ring)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: p.ring)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: kAccent, width: 1.4)),
                ),
              ),
              if (hint.isNotEmpty)
                Positioned.fill(
                  child: IgnorePointer(
                    child: ValueListenableBuilder<TextEditingValue>(
                      valueListenable: c,
                      builder: (BuildContext ctx, TextEditingValue v, Widget? _) {
                        if (v.text.isNotEmpty) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Align(
                            alignment: numeric || ar ? Alignment.centerRight : Alignment.centerLeft,
                            child: Text(hint, style: MoneyText.base(p, size: 13, color: p.ink3, height: 1.3, tracking: 0)),
                          ),
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// One goal: what it is, what is saved against what it needs, and how far
/// along it is. Tapping opens it for editing.
class _GoalRow extends StatelessWidget {
  const _GoalRow({required this.goal, required this.p, required this.t, required this.ar, required this.onTap});

  final Goal goal;
  final Palette p;
  final MoneyStrings t;
  final bool ar;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final double ratio = goal.progress;
    final bool done = ratio >= 1;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: p.ring))),
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    goal.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MoneyText.base(p, size: 14, w: FontWeight.w600, height: 1.25, tracking: -0.01),
                  ),
                ),
                const SizedBox(width: 8),
                // No forced LTR here: with the word "of" between the two
                // figures, the pair has to read in the sentence's own
                // direction, so Arabic reads saved, of, target from the right.
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(formatMoney(goal.saved), style: MoneyText.base(p, size: 13, w: FontWeight.w600, height: 1.2, tracking: 0)),
                    Text(' ${t.ofLabel} ', style: MoneyText.base(p, size: 12, color: p.ink3, height: 1.2, tracking: 0)),
                    Text(formatMoney(goal.target), style: MoneyText.base(p, size: 12.5, w: FontWeight.w500, color: p.ink3, height: 1.2, tracking: 0)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 9),
            Bar(value: ratio, height: 5, fill: done ? p.pos : kAccent),
            const SizedBox(height: 6),
            Text(
              done ? t.goalDone : '${(ratio * 100).round()}%',
              style: MoneyText.base(p, size: 11.5, w: FontWeight.w500, color: done ? p.pos : p.ink3, height: 1.2, tracking: 0),
            ),
          ],
        ),
      ),
    );
  }
}

class _GoalSheet extends StatefulWidget {
  const _GoalSheet({required this.store, required this.goal, required this.p, required this.t, required this.ar});

  final MoneyStore store;
  final Goal? goal;
  final Palette p;
  final MoneyStrings t;
  final bool ar;

  @override
  State<_GoalSheet> createState() => _GoalSheetState();
}

class _GoalSheetState extends State<_GoalSheet> {
  late final TextEditingController _name = TextEditingController(text: widget.goal?.name ?? '');
  late final TextEditingController _target = TextEditingController(
    text: widget.goal == null ? '' : formatMoney(widget.goal!.target),
  );
  late final TextEditingController _saved = TextEditingController(
    text: widget.goal == null || widget.goal!.saved == 0 ? '' : formatMoney(widget.goal!.saved),
  );
  String _error = '';
  bool _confirmDelete = false;

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    _saved.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final String name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = widget.t.errGoalName);
      return;
    }
    final String rawTarget = _target.text.trim().replaceAll(',', '');
    final double target = rawTarget.isEmpty ? double.nan : (double.tryParse(rawTarget) ?? double.nan);
    if (target.isNaN || target <= 0) {
      setState(() => _error = widget.t.errAmount);
      return;
    }
    final String rawSaved = _saved.text.trim().replaceAll(',', '');
    final double saved = rawSaved.isEmpty ? 0 : (double.tryParse(rawSaved) ?? double.nan);
    if (saved.isNaN || saved < 0) {
      setState(() => _error = widget.t.errAmount);
      return;
    }
    await widget.store.saveGoal(Goal(
      id: widget.goal?.id ?? widget.store.nextGoalId(),
      name: name,
      saved: saved,
      target: target,
    ));
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    await widget.store.deleteGoal(widget.goal!.id);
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
                  decoration: BoxDecoration(color: p.ring, borderRadius: BorderRadius.circular(999)),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                widget.goal == null ? t.addGoal : t.editGoal,
                style: MoneyText.base(p, size: 17, w: FontWeight.w700, height: 1.2, tracking: -0.01),
              ),
              const SizedBox(height: 16),
              _goalField(p, t.goalName, _name, TextInputType.text, t.goalNamePlaceholder, maxLength: 28),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: _goalField(p, '${t.goalTarget} (${t.currency})', _target, const TextInputType.numberWithOptions(decimal: true), '0'),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _goalField(p, t.goalSaved, _saved, const TextInputType.numberWithOptions(decimal: true), '0'),
                  ),
                ],
              ),
              if (_error.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                Text(_error, style: MoneyText.base(p, size: 12, w: FontWeight.w500, color: p.neg, height: 1.3, tracking: 0)),
              ],
              const SizedBox(height: 18),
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
                        child: Text(t.cancel, style: MoneyText.base(p, size: 13.5, w: FontWeight.w600, color: p.ink2, height: 1.2, tracking: 0)),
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
                        decoration: BoxDecoration(color: kAccent, borderRadius: BorderRadius.circular(14)),
                        child: Text(t.save, style: MoneyText.base(p, size: 13.5, w: FontWeight.w700, color: Colors.white, height: 1.2, tracking: 0)),
                      ),
                    ),
                  ),
                ],
              ),
              if (widget.goal != null) ...<Widget>[
                const SizedBox(height: 12),
                if (_confirmDelete)
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(t.confirmDeleteGoal, style: MoneyText.base(p, size: 12.5, w: FontWeight.w500, color: p.ink2, height: 1.3, tracking: 0)),
                      ),
                      GestureDetector(onTap: _delete, child: Text(t.confirmYes, style: MoneyText.base(p, size: 12.5, w: FontWeight.w700, color: p.neg, height: 1.2, tracking: 0))),
                      const SizedBox(width: 16),
                      GestureDetector(onTap: () => setState(() => _confirmDelete = false), child: Text(t.confirmNo, style: MoneyText.link(p))),
                    ],
                  )
                else
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: GestureDetector(
                      onTap: () => setState(() => _confirmDelete = true),
                      child: Text(t.delete, style: MoneyText.base(p, size: 12.5, w: FontWeight.w600, color: p.neg, height: 1.2, tracking: 0)),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _goalField(Palette p, String label, TextEditingController c, TextInputType type, String hint, {int? maxLength}) {
    final bool numeric = type == TextInputType.number || type == const TextInputType.numberWithOptions(decimal: true);
    final bool ar = widget.ar;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label.toUpperCase(), style: MoneyText.label(p)),
        const SizedBox(height: 6),
        Directionality(
          textDirection: numeric ? TextDirection.ltr : (ar ? TextDirection.rtl : TextDirection.ltr),
          child: Stack(
            children: <Widget>[
              TextField(
                controller: c,
                keyboardType: type,
                textDirection: numeric ? TextDirection.ltr : (ar ? TextDirection.rtl : TextDirection.ltr),
                textAlign: numeric || ar ? TextAlign.right : TextAlign.left,
                inputFormatters: numeric ? <TextInputFormatter>[FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))] : null,
                maxLength: maxLength,
                style: MoneyText.base(p, size: 14, w: FontWeight.w600, height: 1.3, tracking: 0),
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: p.surface2,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: p.ring)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: p.ring)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: kAccent, width: 1.4)),
                ),
              ),
              if (hint.isNotEmpty)
                Positioned.fill(
                  child: IgnorePointer(
                    child: ValueListenableBuilder<TextEditingValue>(
                      valueListenable: c,
                      builder: (BuildContext ctx, TextEditingValue v, Widget? _) {
                        if (v.text.isNotEmpty) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Align(
                            alignment: numeric || ar ? Alignment.centerRight : Alignment.centerLeft,
                            child: Text(hint, style: MoneyText.base(p, size: 13, color: p.ink3, height: 1.3, tracking: 0)),
                          ),
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
