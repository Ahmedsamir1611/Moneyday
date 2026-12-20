import 'package:flutter/material.dart';

import '../data/format.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../design/account_state.dart';
import '../design/components.dart';
import '../design/motion.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';

/// An account, looked at rather than edited.
///
/// A normal tap on any account row lands here: what it holds, what moved this
/// month, and its recent transactions. A card carries what a card owes as well:
/// what is due, when, what is left of the limit, its charges with their own
/// state, and the repayments that cleared them. Editing is a long press on the
/// row, so looking at an account never opens a form.
Future<void> showAccountDetail(
  BuildContext context, {
  required MoneyStore store,
  required Account account,
  VoidCallback? onEdit,
  VoidCallback? onDelete,
}) {
  final MoneyScope scope = MoneyScope.of(context);
  return Navigator.of(context).push<void>(
    appPageRoute<void>(
      MoneyScope(
        palette: scope.palette,
        strings: scope.strings,
        rtl: scope.rtl,
        store: store,
        child: _AccountDetail(
          store: store,
          account: account,
          onEdit: onEdit,
          onDelete: onDelete,
        ),
      ),
    ),
  );
}

class _AccountDetail extends StatelessWidget {
  const _AccountDetail({
    required this.store,
    required this.account,
    this.onEdit,
    this.onDelete,
  });

  /// The visible way to change or remove this account. Editing used to be a
  /// long press on the row and nothing else, so anyone who typed the opening
  /// balance wrong had to guess; the long press stays as a shortcut.
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  final MoneyStore store;
  final Account account;

  @override
  Widget build(BuildContext context) {
    final MoneyScope scope = MoneyScope.of(context);
    final Palette p = scope.palette;
    final MoneyStrings t = scope.strings;
    final MoneyData d = store.data;
    final bool ar = t.ar;
    final bool card = account.kind == 'card';

    // Everything logged against this account, transfers included, which is what
    // it holds now.
    double balance = account.opening;
    double monthIn = 0;
    double monthOut = 0;
    final List<Entry> rows = <Entry>[];
    for (final Entry e in d.entries) {
      final bool mine =
          e.accountId == account.id || e.toAccountId == account.id;
      if (!mine) continue;
      if (e.type == 'in' && e.accountId == account.id) balance += e.amount;
      if (e.type == 'out' && e.accountId == account.id) balance -= e.amount;
      if (e.type == 'xfer') {
        if (e.accountId == account.id) balance -= e.amount;
        if (e.toAccountId == account.id) balance += e.amount;
      }
      if (d.inPeriod(d.month, e) && e.type != 'xfer') {
        if (e.type == 'in' && e.accountId == account.id) monthIn += e.amount;
        if (e.type == 'out' && e.accountId == account.id) monthOut += e.amount;
      }
      rows.add(e);
    }
    rows.sort(
      (Entry a, Entry b) =>
          b.date == a.date ? b.id.compareTo(a.id) : b.date.compareTo(a.date),
    );

    final double owed = card ? d.cardOwed(account) : 0;
    final double available = card ? d.cardAvailable(account) : 0;
    final DateTime? nextDue = card ? d.cardNextDue(account) : null;
    final List<Entry> charges = <Entry>[
      for (final Entry e in rows)
        if (card && e.type == 'out' && e.accountId == account.id) e,
    ];
    final List<Entry> repayments = <Entry>[
      for (final Entry e in rows)
        if (card && e.type == 'xfer' && e.toAccountId == account.id) e,
    ];

    /// The row's name: its category first, then the merchant, then what kind of
    /// movement it is. Never an empty title.
    String _titleOf(MoneyData d, Entry e, bool ar) {
      final String cat = d.categoryOf(e.categoryId)?.name(ar) ?? '';
      if (cat.isNotEmpty) return cat;
      if (e.merchant.isNotEmpty) return e.merchant;
      if (e.description.isNotEmpty) return e.description;
      if (e.isTransfer) return t.transfer;
      return e.isIncome ? t.income : t.expense;
    }

    String ymd(DateTime v) =>
        '${v.year.toString().padLeft(4, '0')}-${v.month.toString().padLeft(2, '0')}-${v.day.toString().padLeft(2, '0')}';

    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: CanvasBackground(
          spec: p.canvasSpec,
          child: ListView(
            padding: EdgeInsets.only(bottom: 32 + bottomInset(context)),
            children: <Widget>[
              TopBar(
                title: account.name,
                subtitle: _kindLabel(t, account.kind),
                actions: <Widget>[
                  if (onEdit != null)
                    PillButton(
                      icon: Icons.edit_rounded,
                      semanticLabel: t.editAccount,
                      onTap: onEdit,
                    ),
                  if (onDelete != null) ...<Widget>[
                    const SizedBox(width: 8),
                    PillButton(
                      icon: Icons.delete_outline_rounded,
                      semanticLabel: t.delete,
                      onTap: onDelete,
                    ),
                  ],
                ],
                leading: _mark(p, account),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.page),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: <Color>[kAccent, kAccentSecond],
                    ),
                    borderRadius: BorderRadius.circular(Radii.panel),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        card ? t.cardDue : t.balance,
                        style: MoneyText.base(
                          p,
                          size: 12.5,
                          w: FontWeight.w600,
                          color: Colors.white.withValues(alpha: 0.78),
                          height: 1.2,
                          tracking: 0,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: <Widget>[
                          AnimatedAmount(
                            value: card ? owed : balance,
                            fromZeroOnFirst: true,
                            builder: (BuildContext c, double v) => Text(
                              formatMoney(v),
                              style: MoneyText.base(
                                p,
                                size: 30,
                                w: FontWeight.w800,
                                color: Colors.white,
                                height: 1.1,
                                tracking: -0.02,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            currencyLabel(
                              account.currency.isEmpty
                                  ? d.defaultCurrency
                                  : account.currency,
                              ar,
                            ),
                            style: MoneyText.base(
                              p,
                              size: 13,
                              w: FontWeight.w600,
                              color: Colors.white.withValues(alpha: 0.8),
                              height: 1.1,
                              tracking: 0,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        card
                            ? (nextDue == null
                                  ? t.cardDueNow
                                  : t.cardDueOn(
                                      shortDate(ymd(nextDue), ar: ar),
                                    ))
                            : '${t.cardAvailable} ${formatMoney(balance)}',
                        style: MoneyText.base(
                          p,
                          size: 11.5,
                          w: FontWeight.w500,
                          color: Colors.white.withValues(alpha: 0.85),
                          height: 1.35,
                          tracking: 0,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // The two tiles are period figures, so the period is on the
              // screen. Without this line a quiet period reads as a broken
              // total while the list underneath shows a whole history.
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.page),
                child: Text(
                  '${t.income} · ${t.spent} · ${periodLabel(d.month, d.settings.monthStart, ar: ar)}',
                  style: MoneyText.label(p),
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.page),
                child: Row(
                  children: <Widget>[
                    // A card takes no money in: a repayment is not income, so
                    // the card shows what was spent and what is left, and the
                    // tiles share the width between however many there are.
                    if (!card) ...<Widget>[
                      Expanded(
                        child: _cell(p, t.income, formatMoney(monthIn), p.pos),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: _cell(p, t.spent, formatMoney(monthOut), p.ink),
                    ),
                    if (card) ...<Widget>[
                      const SizedBox(width: 10),
                      Expanded(
                        child: _cell(
                          p,
                          t.cardAvailable,
                          formatMoney(available),
                          p.accentText,
                          note: 'of ${formatMoney(account.limit)}',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (card && charges.isNotEmpty) ...<Widget>[
                const SizedBox(height: 18),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.page),
                  child: Text(
                    t.cardChargesLabel.toUpperCase(),
                    style: MoneyText.label(p),
                  ),
                ),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.page),
                  child: Column(
                    children: <Widget>[
                      for (int i = 0; i < charges.length; i++)
                        MoneyRow(
                          showTop: i > 0,
                          // The category names the row; the merchant is a
                          // detail beside the date, the same way Activity reads.
                          title: _titleOf(d, charges[i], ar),
                          sub: <String>[
                            charges[i].merchant,
                            shortDate(charges[i].date, ar: ar),
                          ].where((String s) => s.isNotEmpty).join(' · '),
                          amount: formatMoney(charges[i].amount),
                          isIncome: false,
                          note: _chargeNote(d, t, account, charges[i], ymd),
                        ),
                    ],
                  ),
                ),
              ],
              if (card && repayments.isNotEmpty) ...<Widget>[
                const SizedBox(height: 18),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.page),
                  child: Text(
                    t.cardRepaymentsLabel.toUpperCase(),
                    style: MoneyText.label(p),
                  ),
                ),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.page),
                  child: Column(
                    children: <Widget>[
                      for (int i = 0; i < repayments.length; i++)
                        MoneyRow(
                          showTop: i > 0,
                          title: t.cardRepayment,
                          sub: shortDate(repayments[i].date, ar: ar),
                          amount: formatMoney(repayments[i].amount),
                          isIncome: false,
                          icon: Icons.south_west_rounded,
                          iconColor: p.pos,
                        ),
                    ],
                  ),
                ),
              ],
              // A card's charges and repayments are its whole story; a
              // transactions list under them would repeat the same rows.
              if (accountPending(store)) ...<Widget>[
                const SizedBox(height: 18),
                AccountPending(
                  store: store,
                  p: p,
                  t: t,
                  kind: SkeletonKind.accountPage,
                ),
              ] else if (!card) ...<Widget>[
                const SizedBox(height: 18),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.page),
                  child: Text(
                    t.recentTransactions.toUpperCase(),
                    style: MoneyText.label(p),
                  ),
                ),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.page),
                  child: Column(
                    children: <Widget>[
                      for (int i = 0; i < rows.take(12).length; i++)
                        MoneyRow(
                          showTop: i > 0,
                          title: _titleOf(d, rows[i], ar),
                          sub: <String>[
                            rows[i].merchant,
                            shortDate(rows[i].date, ar: ar),
                            rows[i].time,
                          ].where((String s) => s.isNotEmpty).join(' · '),
                          amount: formatMoney(rows[i].amount),
                          isIncome: rows[i].isIncome,
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// What is still owed on one charge, and when. A charge a repayment only
  /// part-paid says how much is left, so the row can never imply more is due
  /// than the header above it.
  String _chargeNote(
    MoneyData d,
    MoneyStrings t,
    Account card,
    Entry charge,
    String Function(DateTime) ymd,
  ) {
    final double left = d.cardRemainingFor(card, charge);
    if (left <= 0) return t.cardSettled;
    final String when = t.cardDueOn(
      shortDate(ymd(d.dueDateFor(charge, card)), ar: t.ar),
    );
    if (left >= charge.amount - 0.005) return when;
    return '${t.cardLeftOn(formatMoney(left))} · $when';
  }

  Widget _cell(
    Palette p,
    String label,
    String value,
    Color color, {
    String note = '',
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(Radii.panel),
        border: Border.all(color: p.ring),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // The number is the subject; the label sits under it, quiet, so the
          // eye lands on the figure first in both languages.
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: MoneyText.base(
              p,
              size: 17,
              w: FontWeight.w800,
              color: color,
              height: 1.15,
              tracking: -0.01,
            ),
          ),
          if (note.isNotEmpty) ...<Widget>[
            const SizedBox(height: 1),
            Text(
              note,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: MoneyText.base(
                p,
                size: 10,
                w: FontWeight.w500,
                color: p.ink3,
                height: 1.2,
                tracking: 0,
              ),
            ),
          ],
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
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
    );
  }

  /// The bank's own mark where the account has one, its type's icon where it
  /// does not, so the header is never empty and never the app's own mark.
  Widget _mark(Palette p, Account account) {
    if (account.icon.startsWith('assets/')) {
      return Container(
        width: 42,
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Image.asset(
            account.icon,
            width: 26,
            height: 26,
            fit: BoxFit.contain,
          ),
        ),
      );
    }
    final IconData icon = switch (account.kind) {
      'bank' => Icons.account_balance_rounded,
      'wallet' => Icons.smartphone_rounded,
      'card' => Icons.credit_card_rounded,
      _ => Icons.payments_rounded,
    };
    return Container(
      width: 42,
      height: 42,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: p.surface2,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.ring),
      ),
      child: Icon(icon, size: 20, color: p.ink2),
    );
  }

  static String _kindLabel(MoneyStrings t, String kind) {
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
}
