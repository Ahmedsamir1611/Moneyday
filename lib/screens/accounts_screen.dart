import 'package:flutter/material.dart';

import '../design/motion.dart';

import 'package:flutter/services.dart';

import '../data/format.dart';
import '../data/banks.dart';
import '../data/attachments.dart';
import '../data/models.dart';
import '../data/sms_inbox.dart';
import '../data/store.dart';
import 'account_detail_page.dart';
import '../design/components.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../design/category_pic.dart';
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
    if (reviewEditAccount.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        for (final Account a in widget.store.data.accounts) {
          if (a.id == reviewEditAccount) {
            _openAccount(a);
            return;
          }
        }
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
    // A card is a liability: the row shows what is owed on it, not a balance.
    if (a.kind == 'card') return _d.cardOwed(a);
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
      useSafeArea: true,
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
      useSafeArea: true,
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
    // The total is the default currency's only. An account held in another
    // currency is shown with its own total underneath, never added in.
    double total = 0;
    for (final Account a in accounts) {
      final String cur = a.currency.isEmpty ? _d.defaultCurrency : a.currency;
      if (cur != _d.defaultCurrency) continue;
      // A card is a debt. Adding what it owes to what he holds would say he
      // has money he does not have; the card's own row carries the number.
      if (a.kind == 'card') continue;
      total += _balanceFor(a);
    }
    final List<String> otherCurrencies = _d.otherCurrencies;

    return ListView(
      padding: EdgeInsets.only(bottom: 176 + bottomInset(context)),
      children: <Widget>[
        TopBar(
          title: t.accounts,
          subtitle: t.subAccounts,
          actions: <Widget>[SettingsButton(store: widget.store)],
        ),
        const SizedBox(height: 4),
        _AccountsHero(
          label: t.totalAcross,
          value: formatMoney(total),
          valueNumber: total,
          currency: currencyLabel(_d.defaultCurrency, ar),
          note: t.accountsHint,
          negative: total < 0,
          ar: ar,
        ),
        // Each other currency on its own line: a total across currencies would
        // be a number that means nothing.
        if (otherCurrencies.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.page, 12, Space.page, 2),
            child: Row(
              children: <Widget>[
                Text(
                  '${t.alsoHeld}  ',
                  style: MoneyText.base(
                    p,
                    size: 11.5,
                    w: FontWeight.w500,
                    color: p.ink3,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
                Expanded(
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    children: <Widget>[
                      for (final String cur in otherCurrencies)
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            '${formatMoney(_d.balanceByCurrency[cur] ?? 0)} ${currencyLabel(cur, ar)}',
                            style: MoneyText.base(
                              p,
                              size: 12,
                              w: FontWeight.w600,
                              color: p.ink2,
                              height: 1.2,
                              tracking: 0,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.page, 6, Space.page, 0),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  t.accounts.toUpperCase(),
                  style: MoneyText.label(p),
                ),
              ),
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
            child: FadeIn(
              child: Text(
                t.noAccounts,
                style: MoneyText.base(
                  p,
                  size: 12.5,
                  color: p.ink3,
                  height: 1.4,
                  tracking: 0,
                ),
              ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.page),
            child: Column(
              children: <Widget>[
                for (final Account a in accounts)
                  _AccountRow(
                    account: a,
                    fromMessages: widget.store.sms.writesInto(a.id),
                    kindLabel: _kindLabel(t, a.kind),
                    icon: _kindIcon(a.kind),
                    balance: _balanceFor(a),
                    subtitle: a.kind == 'card'
                        ? '${_kindLabel(t, a.kind)} · ${t.cardAvailable} ${t.cardAvailableOf(formatMoney(_d.cardAvailable(a)), formatMoney(a.limit))}'
                        : '',
                    dueLabel: a.kind == 'card'
                        ? (_d.cardNextDue(a) == null
                              ? t.cardDueNow
                              : t.cardDueOn(
                                  shortDate(_ymd(_d.cardNextDue(a)!), ar: ar),
                                ))
                        : '',
                    currency:
                        (a.currency.isEmpty || a.currency == _d.defaultCurrency)
                        ? ''
                        : currencyLabel(a.currency, ar),
                    p: p,
                    t: t,
                    ar: ar,
                    // Tap looks, long press edits. A card's tap opens the
                    // breakdown; every other account opens the same read-only
                    // page without the card's numbers.
                    onTap: () => showAccountDetail(
                      context,
                      store: widget.store,
                      account: a,
                    ),
                    onLongPress: () => _openAccount(a),
                  ),
              ],
            ),
          ),
        if (accounts.length > 1)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.page, 16, Space.page, 0),
            child: GestureDetector(
              onTap: () =>
                  showEntryPage(context, store: widget.store, type: 'xfer'),
              child: Container(
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: p.surface2,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.ring),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(Icons.swap_horiz_rounded, size: 18, color: p.ink2),
                    const SizedBox(width: 8),
                    Text(
                      t.transfer,
                      style: MoneyText.base(
                        p,
                        size: 13.5,
                        w: FontWeight.w600,
                        color: p.ink2,
                        height: 1.2,
                        tracking: 0,
                      ),
                    ),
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
              Expanded(
                child: Text(t.goal.toUpperCase(), style: MoneyText.label(p)),
              ),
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
            child: Text(
              t.noGoals,
              style: MoneyText.base(
                p,
                size: 12.5,
                color: p.ink3,
                height: 1.4,
                tracking: 0,
              ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.page),
            child: Column(
              children: <Widget>[
                for (final Goal g in _d.goals)
                  _GoalRow(
                    goal: g,
                    p: p,
                    t: t,
                    ar: ar,
                    onTap: () => _openGoal(g),
                  ),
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
    this.valueNumber,
  });

  final String label;
  final String value;

  /// The total as a number, so the card counts up to it as the page opens.
  final double? valueNumber;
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
                    child: valueNumber == null
                        ? Text(
                            value,
                            style: MoneyText.base(
                              p,
                              size: 34,
                              w: FontWeight.w700,
                              color: Colors.white,
                              height: 1.05,
                              tracking: -0.02,
                            ),
                          )
                        : AnimatedAmount(
                            value: valueNumber!,
                            fromZeroOnFirst: true,
                            builder: (BuildContext ctx, double v) => Text(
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
          const SizedBox(height: 10),
          Text(
            note,
            style: MoneyText.base(
              p,
              size: 11.5,
              w: FontWeight.w500,
              color: Colors.white.withValues(alpha: 0.82),
              height: 1.35,
              tracking: 0,
            ),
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
    this.onLongPress,
    this.currency = '',
    this.fromMessages = false,
    this.subtitle = '',
    this.dueLabel = '',
  });

  final Account account;

  /// A card's own line: what is left of its limit. Empty on every other kind.
  final String subtitle;

  /// When a card's money is due. Empty on every other kind.
  final String dueLabel;
  final String kindLabel;
  final IconData icon;
  final double balance;

  /// Shown only when this account is held in something other than the default
  /// currency, so the ordinary case stays as quiet as it was.
  final String currency;
  final Palette p;
  final MoneyStrings t;
  final bool ar;
  final VoidCallback onTap;

  /// Long press edits. The two gestures never fire together.
  final VoidCallback? onLongPress;

  /// True when the automation writes into this account, so the list says which
  /// accounts the messages feed rather than leaving that to the other screen.
  final bool fromMessages;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      behavior: HitTestBehavior.opaque,
      child: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: p.ring)),
        ),
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: <Widget>[
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              // A bank's mark sits on a white plate, never on the tile: some of
              // them are drawn in near-black (Telda's wordmark is pure black) and
              // on a dark tile they disappeared. The detail page has always done
              // this; the list and the picker now do it too, so a mark is legible
              // in both themes without a variant of every asset.
              decoration: BoxDecoration(
                color:
                    account.pic.isNotEmpty || account.icon.startsWith('assets/')
                    ? Colors.white
                    : p.surface2,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.ring),
              ),
              // A logo he chose from his own device comes first, then a bank's
              // own mark, then the account's icon.
              child: account.pic.isNotEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(4),
                      child: StoredPicture(
                        picKey: account.pic,
                        size: 30,
                        radius: 8,
                      ),
                    )
                  : account.icon.startsWith('assets/')
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: Image.asset(
                        account.icon,
                        width: 26,
                        height: 26,
                        fit: BoxFit.contain,
                      ),
                    )
                  : Icon(icon, size: 19, color: p.ink2),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          account.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: MoneyText.base(
                            p,
                            size: 14,
                            w: FontWeight.w600,
                            height: 1.25,
                            tracking: -0.01,
                          ),
                        ),
                      ),
                      if (fromMessages) ...<Widget>[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: p.accentWash,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            t.fromMessages,
                            style: MoneyText.base(
                              p,
                              size: 9.5,
                              w: FontWeight.w700,
                              color: p.accentText,
                              height: 1.1,
                              tracking: 0,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle.isNotEmpty
                        ? subtitle
                        : '$kindLabel · ${t.openingBalance} ${formatMoney(account.opening)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MoneyText.base(
                      p,
                      size: 11.5,
                      w: FontWeight.w500,
                      color: p.ink3,
                      height: 1.2,
                      tracking: 0,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    currency.isEmpty
                        ? formatMoney(balance)
                        : '${formatMoney(balance)} $currency',
                    style: MoneyText.base(
                      p,
                      size: 14,
                      w: FontWeight.w700,
                      color: balance < 0 ? p.neg : p.ink,
                      height: 1.2,
                      tracking: 0,
                    ),
                  ),
                  if (dueLabel.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      dueLabel,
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
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One bank's mark: its own logo where it has a clean one, its initial where it
/// does not. Never a broken or borrowed image.
class _BankTile extends StatelessWidget {
  const _BankTile({required this.bank, required this.p});

  final Bank bank;
  final Palette p;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bank.asset.isEmpty ? p.surface2 : Colors.white,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: p.ring),
      ),
      child: bank.asset.isEmpty
          ? Text(
              bank.initial,
              style: MoneyText.base(
                p,
                size: 14,
                w: FontWeight.w700,
                color: p.ink2,
                height: 1.1,
                tracking: 0,
              ),
            )
          : Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(7),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: Image.asset(
                  bank.asset,
                  width: 26,
                  height: 26,
                  fit: BoxFit.contain,
                ),
              ),
            ),
    );
  }
}

class _AccountSheet extends StatefulWidget {
  const _AccountSheet({
    required this.store,
    required this.account,
    required this.p,
    required this.t,
    required this.ar,
  });

  final MoneyStore store;
  final Account? account;
  final Palette p;
  final MoneyStrings t;
  final bool ar;

  @override
  State<_AccountSheet> createState() => _AccountSheetState();
}

class _AccountSheetState extends State<_AccountSheet> {
  late final TextEditingController _name = TextEditingController(
    text: widget.account?.name ?? '',
  );
  late final TextEditingController _keyInput = TextEditingController();
  late List<String> _keys = List<String>.from(
    widget.account?.keys ?? const <String>[],
  );
  // A new account has no grace period yet, and reading one off it here threw
  // before the sheet could save: the card fields are only touched when Save
  // runs, so the throw landed after the name check and the button did nothing.
  late final TextEditingController _days = TextEditingController(
    text:
        '${(widget.account?.graceDays ?? 0) == 0 ? MoneyData.cardGraceDays : widget.account!.graceDays}',
  );
  late final TextEditingController _limit = TextEditingController(
    text: (widget.account?.limit ?? 0) == 0
        ? ''
        : formatMoney(widget.account!.limit).replaceAll(',', ''),
  );
  late final TextEditingController _opening = TextEditingController(
    text: widget.account == null || widget.account!.opening == 0
        ? ''
        : formatMoney(widget.account!.opening),
  );
  late String _kind = widget.account?.kind ?? 'cash';

  /// The chosen bank's logo, when it has one. Empty means a monogram or the
  /// kind's own icon, which is what an account typed by hand gets.
  late String _bankAsset = (widget.account?.icon ?? '').startsWith('assets/')
      ? widget.account!.icon
      : '';

  /// A saved account already knows its bank through the logo it carries, so the
  /// field shows that bank instead of a placeholder on an account that plainly
  /// has one.
  late String _bankName = _savedBankName(widget.account?.icon ?? '');
  late String _bankPic = widget.account?.pic ?? '';
  late String _currency = (widget.account?.currency.isNotEmpty ?? false)
      ? widget.account!.currency
      : widget.store.data.defaultCurrency;
  String _error = '';

  @override
  void dispose() {
    _name.dispose();
    _opening.dispose();
    _limit.dispose();
    _days.dispose();
    _keyInput.dispose();
    super.dispose();
  }

  /// A bank that is not in the list: he types the name and, if he wants, picks
  /// its logo from his own device. It is stored like any other account - the
  /// picture lives in the attachment store, the account keeps the key - so a
  /// bank he adds is not a second-class row: he can rename it, change its logo
  /// or delete it exactly like the built-in ones.
  Future<_CustomBank?> _customBankSheet(Palette p, MoneyStrings t, bool ar) {
    final TextEditingController name = TextEditingController(
      text: _bankName == t.otherBank ? '' : _bankName,
    );
    String pic = _bankPic;
    return showModalBottomSheet<_CustomBank>(
      useSafeArea: true,
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      sheetAnimationStyle: kSheetStyle,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) setSheet) =>
            Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom,
              ),
              child: Directionality(
                textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
                child: Container(
                  padding: EdgeInsets.fromLTRB(
                    Space.page,
                    14,
                    Space.page,
                    14 + bottomInset(context),
                  ),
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
                        t.otherBank,
                        style: MoneyText.base(
                          p,
                          size: 15,
                          w: FontWeight.w700,
                          height: 1.2,
                          tracking: 0,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        height: 48,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: p.surface2,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: p.ring),
                        ),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: TextField(
                                controller: name,
                                autofocus: true,
                                style: MoneyText.base(
                                  p,
                                  size: 14,
                                  w: FontWeight.w600,
                                  height: 1.2,
                                  tracking: 0,
                                ),
                                decoration: InputDecoration(
                                  isCollapsed: true,
                                  border: InputBorder.none,
                                  hintText: t.newBankNameHint,
                                  hintStyle: MoneyText.base(
                                    p,
                                    size: 13,
                                    color: p.ink3,
                                    height: 1.2,
                                    tracking: 0,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      GestureDetector(
                        onTap: () async {
                          if (!canPickPicture) return;
                          final PickedPicture got = await pickPicture();
                          if (!got.ok) return;
                          if (ctx.mounted) setSheet(() => pic = got.key);
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          height: 44,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: p.surface2,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: p.ring),
                          ),
                          child: Row(
                            children: <Widget>[
                              if (pic.isNotEmpty)
                                StoredPicture(picKey: pic, size: 24, radius: 6)
                              else
                                Icon(
                                  canPickPicture
                                      ? Icons.image_outlined
                                      : Icons.info_outline_rounded,
                                  size: 18,
                                  color: p.ink3,
                                ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  !canPickPicture
                                      ? t.pictureWebOnly
                                      : (pic.isEmpty
                                            ? t.pictureLabel
                                            : t.pictureSaved),
                                  style: MoneyText.base(
                                    p,
                                    size: 12.5,
                                    w: FontWeight.w600,
                                    color: !canPickPicture
                                        ? p.ink3
                                        : (pic.isEmpty ? p.ink : p.accentText),
                                    height: 1.25,
                                    tracking: 0,
                                  ),
                                ),
                              ),
                              if (pic.isNotEmpty && canPickPicture)
                                GestureDetector(
                                  onTap: () => setSheet(() => pic = ''),
                                  behavior: HitTestBehavior.opaque,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 8,
                                    ),
                                    child: Text(
                                      t.pictureRemove,
                                      style: MoneyText.base(
                                        p,
                                        size: 11.5,
                                        w: FontWeight.w600,
                                        color: p.neg,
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
                      const SizedBox(height: 12),
                      GestureDetector(
                        onTap: () {
                          final String clean = name.text.trim();
                          if (clean.isEmpty) return;
                          Navigator.of(ctx).pop(_CustomBank(clean, pic));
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
                            t.save,
                            style: MoneyText.base(
                              p,
                              size: 14,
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
                              w: FontWeight.w700,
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
            ),
      ),
    );
  }

  /// The banks as a list of tiles: the bank's own mark where it has one, its
  /// initial where it does not, and "Another bank" at the end so a bank that is
  /// not in the list is never a dead end.
  Future<Bank?> _showBankPicker(Palette p, MoneyStrings t, bool ar) {
    final ScrollController list = ScrollController();
    final GlobalKey walletsKey = GlobalKey();
    final GlobalKey banksKey = GlobalKey();
    void jump(GlobalKey key) {
      final BuildContext? c = key.currentContext;
      if (c == null) return;
      Scrollable.ensureVisible(
        c,
        duration: const Duration(milliseconds: 260),
        alignment: 0.02,
      );
    }

    return showModalBottomSheet<Bank>(
      useSafeArea: true,
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      sheetAnimationStyle: kSheetStyle,
      builder: (BuildContext ctx) => MoneyScope(
        palette: p,
        strings: t,
        rtl: ar,
        store: widget.store,
        child: Directionality(
          textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
          child: Container(
            padding: EdgeInsets.fromLTRB(
              Space.page,
              14,
              Space.page,
              14 + bottomInset(context),
            ),
            decoration: BoxDecoration(
              color: p.sheet,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(Radii.panel),
              ),
              border: Border.all(color: p.ring),
            ),
            // One scrollable, with a ceiling: the old sheet put a shrink-wrapped
            // list inside a scroll view, so the end of the list sat past the
            // bottom of the sheet and the last banks could not be reached.
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.74,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    t.bankLabel,
                    style: MoneyText.base(
                      p,
                      size: 15,
                      w: FontWeight.w700,
                      height: 1.2,
                      tracking: 0,
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Tabs, because a list of twenty is a hunt: each one takes him
                  // straight to its section instead of scrolling to find it.
                  Row(
                    children: <Widget>[
                      if (kBanks.any((Bank b) => b.wallet))
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: _tab(
                            p,
                            t.walletsLabel,
                            () => jump(walletsKey),
                          ),
                        ),
                      _tab(p, t.banksLabel, () => jump(banksKey)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Flexible(
                    child: ListView(
                      controller: list,
                      children: <Widget>[
                        // Two sections, because a wallet is not a bank and Telda
                        // is what he looks for first.
                        if (kBanks.any((Bank b) => b.wallet)) ...<Widget>[
                          Padding(
                            key: walletsKey,
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(
                              t.walletsLabel.toUpperCase(),
                              style: MoneyText.label(p),
                            ),
                          ),
                          for (final Bank b in kBanks.where(
                            (Bank b) => b.wallet,
                          ))
                            _bankRow(ctx, b, p, ar),
                          const SizedBox(height: 10),
                        ],
                        Padding(
                          key: banksKey,
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            t.banksLabel.toUpperCase(),
                            style: MoneyText.label(p),
                          ),
                        ),
                        for (final Bank b in kBanks.where(
                          (Bank b) => !b.wallet,
                        ))
                          GestureDetector(
                            onTap: () => Navigator.of(ctx).pop(b),
                            behavior: HitTestBehavior.opaque,
                            child: Container(
                              height: 52,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              child: Row(
                                children: <Widget>[
                                  _BankTile(bank: b, p: p),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      b.name(ar),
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
                                  ),
                                ],
                              ),
                            ),
                          ),
                        const SizedBox(height: 6),
                        GestureDetector(
                          onTap: () =>
                              Navigator.of(ctx)
                                  .pop(const Bank('other', '', '')),
                          behavior: HitTestBehavior.opaque,
                          child: Container(
                            height: 52,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Row(
                              children: <Widget>[
                                Container(
                                  width: 34,
                                  height: 34,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: p.surface2,
                                    borderRadius: BorderRadius.circular(9),
                                    border: Border.all(color: p.ring),
                                  ),
                                  child: Icon(
                                    Icons.add_rounded,
                                    size: 18,
                                    color: p.accentText,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  t.otherBank,
                                  style: MoneyText.base(
                                    p,
                                    size: 13.5,
                                    w: FontWeight.w700,
                                    color: p.accentText,
                                    height: 1.2,
                                    tracking: 0,
                                  ),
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
        ),
      ),
    );
  }

  /// One tab in the picker: a section he can jump to.
  Widget _tab(Palette p, String label, VoidCallback tap) {
    return GestureDetector(
      onTap: tap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: p.surface2,
          borderRadius: BorderRadius.circular(Radii.control),
          border: Border.all(color: p.ring),
        ),
        child: Text(
          label,
          style: MoneyText.base(
            p,
            size: 11.5,
            w: FontWeight.w600,
            color: p.ink2,
            height: 1.1,
            tracking: 0,
          ),
        ),
      ),
    );
  }

  /// One bank as a row in the picker: its own mark where it has one, its
  /// initial where it does not.
  Widget _bankRow(BuildContext ctx, Bank b, Palette p, bool ar) {
    return GestureDetector(
      onTap: () => Navigator.of(ctx).pop(b),
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          children: <Widget>[
            _BankTile(bank: b, p: p),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                b.name(ar),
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
            ),
          ],
        ),
      ),
    );
  }

  /// The complaint goes away as soon as he changes what it was about. It was
  /// still sitting there after he had typed a name, which read as the sheet
  /// ignoring the field he was typing in.
  void _clearError() {
    if (_error.isEmpty) return;
    setState(() => _error = '');
  }

  Future<void> _save() async {
    final String name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = widget.t.errAccountName);
      return;
    }
    final String raw = _opening.text.trim().replaceAll(',', '');
    final double opening = raw.isEmpty
        ? 0
        : (double.tryParse(raw) ?? double.nan);
    if (opening.isNaN) {
      setState(() => _error = widget.t.errAmount);
      return;
    }
    // Saving an existing account is him naming it: the automation must not
    // rename it again from a later message.
    final String rawLimit = _limit.text.trim().replaceAll(',', '');
    final double limit = rawLimit.isEmpty
        ? 0
        : (double.tryParse(rawLimit) ?? 0);
    final int days = int.tryParse(_days.text.trim()) ?? MoneyData.cardGraceDays;
    // A save that fails must say so in the sheet. Silence here read as the
    // button doing nothing at all, which is the worst way to lose an account.
    try {
      await widget.store.saveAccount(
        Account(
          id: widget.account?.id ?? widget.store.nextAccountId(),
          name: name,
          kind: _kind,
          opening: opening,
          limit: _kind == 'card' ? limit : 0,
          keys: _keys,
          graceDays: _kind == 'card'
              ? (days < 1 ? MoneyData.cardGraceDays : days)
              : 0,
          currency: _currency,
          icon: _bankAsset,
          pic: _bankPic,
        ),
        namedByUser: widget.account != null,
      );
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  /// Deleting an account is a real removal, so it asks first, names the account
  /// and says how many entries go with it. It is written to the account's copy
  /// like any other change: if the write does not land, the account comes back
  /// and the sheet says so.
  Future<void> _deleteAccount(Palette p, MoneyStrings t) async {
    final Account? account = widget.account;
    if (account == null) return;
    final int count = widget.store.entriesInAccount(account.id);
    final bool go =
        await showDialog<bool>(
          context: context,
          builder: (BuildContext ctx) => Directionality(
            textDirection: widget.ar ? TextDirection.rtl : TextDirection.ltr,
            child: AlertDialog(
              backgroundColor: p.sheet,
              title: Text(
                t.deleteAccount,
                style: MoneyText.base(
                  p,
                  size: 16,
                  w: FontWeight.w700,
                  height: 1.3,
                  tracking: 0,
                ),
              ),
              content: Text(
                t.deleteAccountConfirm(account.name, count),
                style: MoneyText.base(
                  p,
                  size: 13.5,
                  w: FontWeight.w500,
                  color: p.ink2,
                  height: 1.4,
                  tracking: 0,
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: Text(t.cancel),
                ),
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: Text(t.delete, style: TextStyle(color: p.neg)),
                ),
              ],
            ),
          ),
        ) ??
        false;
    if (!go) return;
    final String? error = await widget.store.deleteAccountEverywhere(
      account.id,
    );
    if (!mounted) return;
    Navigator.of(context).pop();
    widget.store.showToast(error ?? t.deletedToast);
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
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.88,
          ),
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            16 + MediaQuery.of(context).padding.bottom,
          ),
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
                widget.account == null ? t.addAccount : t.editAccount,
                style: MoneyText.base(
                  p,
                  size: 17,
                  w: FontWeight.w700,
                  height: 1.2,
                  tracking: -0.01,
                ),
              ),
              const SizedBox(height: 16),
              // The fields scroll. The buttons do not: Save and Cancel sit in
              // their final place on the sheet's first frame and stay above the
              // keyboard, so a command is never scrolled for.
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      // The bank picks the name and the mark. "Other" leaves the name
                      // to him, so a bank that is not in the list is never a dead end.
                      Text(
                        t.bankLabel.toUpperCase(),
                        style: MoneyText.label(p),
                      ),
                      const SizedBox(height: 8),
                      PickerField(
                        palette: p,
                        value: _bankName.isEmpty ? t.chooseBank : _bankName,
                        muted: _bankName.isEmpty,
                        icon: Icons.account_balance_rounded,
                        onTap: () async {
                          final Bank? b = await _showBankPicker(p, t, ar);
                          if (b == null) return;
                          if (b.id == 'other') {
                            final _CustomBank? made = await _customBankSheet(
                              p,
                              t,
                              ar,
                            );
                            if (made == null) return;
                            setState(() {
                              _bankName = made.name;
                              _name.text = made.name;
                              _kind = 'bank';
                              _bankAsset = '';
                              _bankPic = made.pic;
                              _error = '';
                            });
                            return;
                          }
                          setState(() {
                            _bankName = b.name(ar);
                            _bankAsset = b.asset;
                            _name.text = b.en;
                            _kind = 'bank';
                            // The name is filled now, so an earlier complaint about a
                            // missing name is no longer true.
                            _error = '';
                          });
                        },
                      ),
                      const SizedBox(height: 14),
                      _field(
                        p,
                        t.accountName,
                        _name,
                        TextInputType.text,
                        t.accountNamePlaceholder,
                        onChanged: (_) => _clearError(),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        t.accountKind.toUpperCase(),
                        style: MoneyText.label(p),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          for (final String k in <String>[
                            'cash',
                            'bank',
                            'wallet',
                            'card',
                          ])
                            _kindChip(
                              p,
                              _kindLabel(t, k),
                              _kind == k,
                              () => setState(() => _kind = k),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      _matchKeys(p, t),
                      const SizedBox(height: 6),
                      Text(
                        t.matchKeysHint,
                        style: MoneyText.base(
                          p,
                          size: 11.5,
                          w: FontWeight.w500,
                          color: p.ink3,
                          height: 1.35,
                          tracking: 0,
                        ),
                      ),
                      if (widget.account != null) ...<Widget>[
                        const SizedBox(height: 14),
                        Text(
                          t.linkSenderLabel.toUpperCase(),
                          style: MoneyText.label(p),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                _linkedSenders.isEmpty
                                    ? t.linkSenderNone
                                    : _linkedSenders.join(', '),
                                style: MoneyText.base(
                                  p,
                                  size: 12,
                                  w: FontWeight.w500,
                                  color: _linkedSenders.isEmpty
                                      ? p.ink3
                                      : p.ink2,
                                  height: 1.3,
                                  tracking: 0,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: _linkSender,
                              child: Container(
                                height: 36,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: p.surface2,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: p.ring),
                                ),
                                child: Text(
                                  t.linkSenderAction,
                                  style: MoneyText.base(
                                    p,
                                    size: 11.5,
                                    w: FontWeight.w700,
                                    color: p.ink2,
                                    height: 1.1,
                                    tracking: 0,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 14),
                      Text(
                        t.currencyLabel.toUpperCase(),
                        style: MoneyText.label(p),
                      ),
                      const SizedBox(height: 8),
                      PickerField(
                        palette: p,
                        value: _currency,
                        icon: Icons.payments_rounded,
                        onTap: () async {
                          final int? picked = await showPickerList(
                            context,
                            title: t.currencyLabel,
                            options: kCurrencies,
                            selected: kCurrencies
                                .indexOf(_currency)
                                .clamp(0, kCurrencies.length - 1),
                            p: p,
                            t: t,
                            ar: ar,
                            store: widget.store,
                          );
                          if (picked != null)
                            setState(() => _currency = kCurrencies[picked]);
                        },
                      ),
                      const SizedBox(height: 14),
                      _field(
                        p,
                        t.openingBalance,
                        _opening,
                        const TextInputType.numberWithOptions(decimal: true),
                        '0',
                        onChanged: (_) => _clearError(),
                      ),
                      if (_kind == 'card') ...<Widget>[
                        const SizedBox(height: 14),
                        _field(
                          p,
                          t.cardLimitLabel,
                          _limit,
                          const TextInputType.numberWithOptions(decimal: true),
                          '0',
                        ),
                        const SizedBox(height: 14),
                        _field(
                          p,
                          t.cardDaysLabel,
                          _days,
                          TextInputType.number,
                          '55',
                        ),
                        const SizedBox(height: 6),
                        Text(
                          t.cardDaysHint,
                          style: MoneyText.base(
                            p,
                            size: 11.5,
                            w: FontWeight.w500,
                            color: p.ink3,
                            height: 1.35,
                            tracking: 0,
                          ),
                        ),
                      ],
                      if (_error.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 8),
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
                      if (widget.account != null) ...<Widget>[
                        const SizedBox(height: 10),
                        GestureDetector(
                          onTap: () => _deleteAccount(p, t),
                          behavior: HitTestBehavior.opaque,
                          child: Container(
                            height: 44,
                            alignment: Alignment.center,
                            child: Text(
                              t.deleteAccount,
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
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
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

  List<String> get _linkedSenders => widget.account == null
      ? const <String>[]
      : widget.store.sendersFor(widget.account!.id);

  /// The account end of the join: pick one of the senders the phone actually
  /// holds and attach it here, instead of waiting for a message to make a
  /// second account.
  Future<void> _linkSender() async {
    final Palette p = widget.p;
    final MoneyStrings t = widget.t;
    await SmsInbox.refreshPermission();
    final List<SmsSenderCount> found = SmsInbox.granted
        ? await SmsInbox.scanSenders()
        : const <SmsSenderCount>[];
    if (!mounted) return;
    if (found.isEmpty) {
      setState(() => _error = t.linkSenderNoMessages);
      return;
    }
    final int? picked = await showPickerList(
      context,
      title: t.linkSenderAction,
      options: <String>[
        for (final SmsSenderCount s in found) '${s.address} · ${s.count}',
      ],
      selected: 0,
      p: p,
      t: t,
      ar: widget.ar,
      store: widget.store,
    );
    if (picked == null || !mounted) return;
    await widget.store.linkSender(found[picked].address, widget.account!.id);
    if (mounted) setState(() {});
  }

  /// The ways a message can name this account: a list he adds to, each one
  /// removable, because one bank prints a card number in one message and a
  /// wallet name in the next.
  Widget _matchKeys(Palette p, MoneyStrings t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(t.matchKeysLabel.toUpperCase(), style: MoneyText.label(p)),
        if (_keys.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final String key in _keys)
                GestureDetector(
                  onTap: () => setState(
                    () => _keys = _keys.where((String k) => k != key).toList(),
                  ),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
                    decoration: BoxDecoration(
                      color: p.surface2,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: p.ring),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          key,
                          style: MoneyText.base(
                            p,
                            size: 12,
                            w: FontWeight.w600,
                            height: 1.1,
                            tracking: 0,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(Icons.close_rounded, size: 13, color: p.ink3),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            Expanded(
              child: _field(
                p,
                '',
                _keyInput,
                TextInputType.text,
                t.matchKeyPlaceholder,
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () {
                final String key = _keyInput.text.trim();
                if (key.isEmpty || _keys.contains(key)) return;
                setState(() {
                  _keys = <String>[..._keys, key];
                  _keyInput.clear();
                });
              },
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: p.surface2,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.ring),
                ),
                child: Text(
                  t.matchKeyAdd,
                  style: MoneyText.base(
                    p,
                    size: 12.5,
                    w: FontWeight.w700,
                    color: p.ink2,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _field(
    Palette p,
    String label,
    TextEditingController c,
    TextInputType type,
    String hint, {
    ValueChanged<String>? onChanged,
  }) {
    final bool numeric =
        type == TextInputType.number ||
        type == const TextInputType.numberWithOptions(decimal: true);
    final bool ar = widget.t.ar;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label.toUpperCase(), style: MoneyText.label(p)),
        const SizedBox(height: 6),
        Directionality(
          textDirection: numeric
              ? TextDirection.ltr
              : (ar ? TextDirection.rtl : TextDirection.ltr),
          child: Stack(
            children: <Widget>[
              TextField(
                controller: c,
                onChanged: onChanged,
                keyboardType: type,
                textDirection: numeric
                    ? TextDirection.ltr
                    : (ar ? TextDirection.rtl : TextDirection.ltr),
                textAlign: numeric || ar ? TextAlign.right : TextAlign.left,
                inputFormatters: numeric
                    ? <TextInputFormatter>[
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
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
                  counterText: '',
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
              if (hint.isNotEmpty)
                Positioned.fill(
                  child: IgnorePointer(
                    child: ValueListenableBuilder<TextEditingValue>(
                      valueListenable: c,
                      builder:
                          (BuildContext ctx, TextEditingValue v, Widget? _) {
                            if (v.text.isNotEmpty)
                              return const SizedBox.shrink();
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              child: Align(
                                alignment: numeric || ar
                                    ? Alignment.centerRight
                                    : Alignment.centerLeft,
                                child: Text(
                                  hint,
                                  style: MoneyText.base(
                                    p,
                                    size: 13,
                                    color: p.ink3,
                                    height: 1.3,
                                    tracking: 0,
                                  ),
                                ),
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
  const _GoalRow({
    required this.goal,
    required this.p,
    required this.t,
    required this.ar,
    required this.onTap,
  });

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
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: p.ring)),
        ),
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
                    style: MoneyText.base(
                      p,
                      size: 14,
                      w: FontWeight.w600,
                      height: 1.25,
                      tracking: -0.01,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // No forced LTR here: with the word "of" between the two
                // figures, the pair has to read in the sentence's own
                // direction, so Arabic reads saved, of, target from the right.
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      formatMoney(goal.saved),
                      style: MoneyText.base(
                        p,
                        size: 13,
                        w: FontWeight.w600,
                        height: 1.2,
                        tracking: 0,
                      ),
                    ),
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
                      formatMoney(goal.target),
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
                ),
              ],
            ),
            const SizedBox(height: 9),
            Bar(value: ratio, height: 5, fill: done ? p.pos : kAccent),
            const SizedBox(height: 6),
            Text(
              done ? t.goalDone : '${(ratio * 100).round()}%',
              style: MoneyText.base(
                p,
                size: 11.5,
                w: FontWeight.w500,
                color: done ? p.pos : p.ink3,
                height: 1.2,
                tracking: 0,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GoalSheet extends StatefulWidget {
  const _GoalSheet({
    required this.store,
    required this.goal,
    required this.p,
    required this.t,
    required this.ar,
  });

  final MoneyStore store;
  final Goal? goal;
  final Palette p;
  final MoneyStrings t;
  final bool ar;

  @override
  State<_GoalSheet> createState() => _GoalSheetState();
}

class _GoalSheetState extends State<_GoalSheet> {
  late final TextEditingController _name = TextEditingController(
    text: widget.goal?.name ?? '',
  );
  late final TextEditingController _target = TextEditingController(
    text: widget.goal == null ? '' : formatMoney(widget.goal!.target),
  );
  late final TextEditingController _saved = TextEditingController(
    text: widget.goal == null || widget.goal!.saved == 0
        ? ''
        : formatMoney(widget.goal!.saved),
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
    final double target = rawTarget.isEmpty
        ? double.nan
        : (double.tryParse(rawTarget) ?? double.nan);
    if (target.isNaN || target <= 0) {
      setState(() => _error = widget.t.errAmount);
      return;
    }
    final String rawSaved = _saved.text.trim().replaceAll(',', '');
    final double saved = rawSaved.isEmpty
        ? 0
        : (double.tryParse(rawSaved) ?? double.nan);
    if (saved.isNaN || saved < 0) {
      setState(() => _error = widget.t.errAmount);
      return;
    }
    await widget.store.saveGoal(
      Goal(
        id: widget.goal?.id ?? widget.store.nextGoalId(),
        name: name,
        saved: saved,
        target: target,
      ),
    );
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
                  decoration: BoxDecoration(
                    color: p.ring,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                widget.goal == null ? t.addGoal : t.editGoal,
                style: MoneyText.base(
                  p,
                  size: 17,
                  w: FontWeight.w700,
                  height: 1.2,
                  tracking: -0.01,
                ),
              ),
              const SizedBox(height: 16),
              _goalField(
                p,
                t.goalName,
                _name,
                TextInputType.text,
                t.goalNamePlaceholder,
                maxLength: 28,
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: _goalField(
                      p,
                      '${t.goalTarget} (${t.currency})',
                      _target,
                      const TextInputType.numberWithOptions(decimal: true),
                      '0',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _goalField(
                      p,
                      t.goalSaved,
                      _saved,
                      const TextInputType.numberWithOptions(decimal: true),
                      '0',
                    ),
                  ),
                ],
              ),
              if (_error.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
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
              if (widget.goal != null) ...<Widget>[
                const SizedBox(height: 12),
                if (_confirmDelete)
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          t.confirmDeleteGoal,
                          style: MoneyText.base(
                            p,
                            size: 12.5,
                            w: FontWeight.w500,
                            color: p.ink2,
                            height: 1.3,
                            tracking: 0,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: _delete,
                        child: Text(
                          t.confirmYes,
                          style: MoneyText.base(
                            p,
                            size: 12.5,
                            w: FontWeight.w700,
                            color: p.neg,
                            height: 1.2,
                            tracking: 0,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      GestureDetector(
                        onTap: () => setState(() => _confirmDelete = false),
                        child: Text(t.confirmNo, style: MoneyText.link(p)),
                      ),
                    ],
                  )
                else
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: GestureDetector(
                      onTap: () => setState(() => _confirmDelete = true),
                      child: Text(
                        t.delete,
                        style: MoneyText.base(
                          p,
                          size: 12.5,
                          w: FontWeight.w600,
                          color: p.neg,
                          height: 1.2,
                          tracking: 0,
                        ),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _goalField(
    Palette p,
    String label,
    TextEditingController c,
    TextInputType type,
    String hint, {
    int? maxLength,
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
        Directionality(
          textDirection: numeric
              ? TextDirection.ltr
              : (ar ? TextDirection.rtl : TextDirection.ltr),
          child: Stack(
            children: <Widget>[
              TextField(
                controller: c,
                keyboardType: type,
                textDirection: numeric
                    ? TextDirection.ltr
                    : (ar ? TextDirection.rtl : TextDirection.ltr),
                textAlign: numeric || ar ? TextAlign.right : TextAlign.left,
                inputFormatters: numeric
                    ? <TextInputFormatter>[
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                      ]
                    : null,
                maxLength: maxLength,
                style: MoneyText.base(
                  p,
                  size: 14,
                  w: FontWeight.w600,
                  height: 1.3,
                  tracking: 0,
                ),
                decoration: InputDecoration(
                  isDense: true,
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
              if (hint.isNotEmpty)
                Positioned.fill(
                  child: IgnorePointer(
                    child: ValueListenableBuilder<TextEditingValue>(
                      valueListenable: c,
                      builder:
                          (BuildContext ctx, TextEditingValue v, Widget? _) {
                            if (v.text.isNotEmpty)
                              return const SizedBox.shrink();
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              child: Align(
                                alignment: numeric || ar
                                    ? Alignment.centerRight
                                    : Alignment.centerLeft,
                                child: Text(
                                  hint,
                                  style: MoneyText.base(
                                    p,
                                    size: 13,
                                    color: p.ink3,
                                    height: 1.3,
                                    tracking: 0,
                                  ),
                                ),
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

/// A date the way the rest of the app stores it, so the formatters take it.
String _ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// The bank a saved account's logo belongs to, or empty when it carries none.
String _savedBankName(String asset) {
  if (!asset.startsWith('assets/')) return '';
  for (final Bank b in kBanks) {
    if (b.asset == asset) return b.en;
  }
  return '';
}

/// What the custom bank sheet came back with: the name he typed and the key of
/// the logo he picked, if he picked one.
class _CustomBank {
  const _CustomBank(this.name, this.pic);
  final String name;
  final String pic;
}
