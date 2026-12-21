import 'package:flutter/material.dart';

import '../data/format.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../design/account_state.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';
import '../screens/account_detail_page.dart';
import '../screens/accounts_screen.dart';
import 'web_frame.dart';

/// Accounts on a window: one card per account, a total for each currency at the
/// top, and the same sheets the phone opens for adding, editing and reading an
/// account.
class WebAccounts extends StatelessWidget {
  const WebAccounts({super.key, required this.store});

  final MoneyStore store;

  @override
  Widget build(BuildContext context) {
    final MoneyData d = store.data;
    final Palette p = MoneyScope.of(context).palette;
    final MoneyStrings t = MoneyScope.of(context).strings;
    final bool ar = t.ar;
    final bool pending = accountPending(store);

    final List<Account> accounts = List<Account>.from(d.accounts)
      ..sort((Account a, Account b) {
        final double ba = d.balanceOfAccount(a) ?? 0;
        final double bb = d.balanceOfAccount(b) ?? 0;
        return bb.compareTo(ba);
      });
    final List<MapEntry<String, double>> totals =
        d.balanceByCurrency.entries.toList()
          ..sort((MapEntry<String, double> a, MapEntry<String, double> b) {
            if (a.key == d.moneyCurrency) return -1;
            if (b.key == d.moneyCurrency) return 1;
            return a.key.compareTo(b.key);
          });

    return WebPage(
      monthLabel: periodLabel(d.month, d.settings.monthStart, ar: ar),
      onPrev: () => store.shiftMonth(-1),
      onNext: () => store.shiftMonth(1),
      title: t.accounts,
      actions: <Widget>[
        GestureDetector(
          onTap: () => showAccountSheet(context, store: store),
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
              t.addAccount,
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
        ),
      ],
      children: <Widget>[
        if (pending)
          WebCard(title: t.accounts, child: WebNote(t.loading))
        else ...<Widget>[
          // One total per currency, each named: there is no rate here, so the
          // two are never added into one number.
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: <Widget>[
              for (final MapEntry<String, double> e in totals)
                _TotalTile(
                  label: ar
                      ? 'إجمالي ${currencyLabel(e.key, ar)}'
                      : '${e.key} total',
                  value: formatMoney(e.value),
                  p: p,
                ),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints c) {
              final int cols = c.maxWidth >= 1100
                  ? 3
                  : (c.maxWidth >= 720 ? 2 : 1);
              final double w = (c.maxWidth - (cols - 1) * 16) / cols;
              return Wrap(
                spacing: 16,
                runSpacing: 16,
                children: <Widget>[
                  for (final Account a in accounts)
                    SizedBox(
                      width: w,
                      child: _AccountCard(
                        account: a,
                        balance: d.balanceOfAccount(a),
                        currency: d.currencyOfAccount(a.id),
                        p: p,
                        t: t,
                        ar: ar,
                        onOpen: () => showAccountDetail(
                          context,
                          store: store,
                          account: a,
                        ),
                        onEdit: () => showAccountSheet(
                          context,
                          store: store,
                          account: a,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          if (accounts.isEmpty) ...<Widget>[
            const SizedBox(height: 16),
            WebCard(title: t.noAccountsTitle, child: WebNote(t.noAccountsBody)),
          ],
        ],
      ],
    );
  }
}

class _TotalTile extends StatelessWidget {
  const _TotalTile({
    required this.label,
    required this.value,
    required this.p,
  });

  final String label;
  final String value;
  final Palette p;

  @override
  Widget build(BuildContext context) {
    return WebPanel(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label.toUpperCase(),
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
            style: MoneyText.base(
              p,
              size: 20,
              w: FontWeight.w600,
              height: 1.15,
              tracking: -0.01,
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountCard extends StatefulWidget {
  const _AccountCard({
    required this.account,
    required this.balance,
    required this.currency,
    required this.p,
    required this.t,
    required this.ar,
    required this.onOpen,
    required this.onEdit,
  });

  final Account account;
  final double? balance;
  final String currency;
  final Palette p;
  final MoneyStrings t;
  final bool ar;
  final VoidCallback onOpen;
  final VoidCallback onEdit;

  @override
  State<_AccountCard> createState() => _AccountCardState();
}

class _AccountCardState extends State<_AccountCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final Palette p = widget.p;
    final Account a = widget.account;
    final double? bal = widget.balance;
    final bool owed = a.kind == 'card';
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onOpen,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(Radii.card),
            border: Border.all(color: _hover ? p.ring : p.rim),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: p.surface2,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      _kindIcon(a.kind),
                      size: 18,
                      color: p.ink3,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          a.name,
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
                          _kindLabel(widget.t, a.kind),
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
                  GestureDetector(
                    onTap: widget.onEdit,
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: p.ring),
                      ),
                      child: Icon(Icons.edit_rounded, size: 14, color: p.ink3),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                owed ? widget.t.balance : widget.t.balance,
                style: MoneyText.base(
                  p,
                  size: 10.5,
                  w: FontWeight.w600,
                  color: p.ink3,
                  height: 1.2,
                  tracking: 0.08,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                bal == null
                    ? '—'
                    : '${formatMoney(bal)} ${currencyLabel(widget.currency, widget.ar)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: MoneyText.base(
                  p,
                  size: 24,
                  w: FontWeight.w600,
                  color: bal != null && bal < 0 ? p.neg : p.ink,
                  height: 1.15,
                  tracking: -0.02,
                ),
              ),
            ],
          ),
        ),
      ),
    );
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
