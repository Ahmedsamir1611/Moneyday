import 'package:flutter/material.dart';
import '../data/format.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../design/components.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import 'entry_page.dart';
import 'settings_page.dart';
import '../review.dart';

/// Activity: month bar, search, the four-way filter, account chips, then the
/// month's rows grouped by day.
class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key, required this.store});
  final MoneyStore store;

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  @override
  void initState() {
    super.initState();
    if (reviewEntrySheet.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showEntryPage(context, store: widget.store, type: reviewEntrySheet);
      });
    }
  }

  int _filter = 0; // 0 all, 1 out, 2 in, 3 xfer
  int _account = 0; // 0 = all accounts
  String _query = '';

  static const List<String> _types = <String>['all', 'out', 'in', 'xfer'];

  @override
  Widget build(BuildContext context) {
    final MoneyScope scope = MoneyScope.of(context);
    final Palette p = scope.palette;
    final MoneyStrings t = scope.strings;
    final MoneyData d = widget.store.data;
    final bool ar = t.ar;

    final List<Entry> rows = d.entries.where((Entry e) {
      if (!d.inPeriod(d.month, e)) return false;
      if (_types[_filter] != 'all' && e.type != _types[_filter]) return false;
      if (_account != 0) {
        final Account acc = d.accounts[_account - 1];
        if (e.accountId != acc.id && e.toAccountId != acc.id) return false;
      }
      if (_query.isNotEmpty) {
        // Same haystack the web app searches: the category in both languages,
        // the note, the month, the time, any tags, and the account's name.
        final Category? cat = d.categoryOf(e.categoryId);
        final String hay = <String>[
          cat?.name(true) ?? '',
          cat?.name(false) ?? '',
          e.merchant,
          e.description,
          e.month,
          e.time,
          e.tags.join(' '),
          _accountName(d, e.accountId),
        ].join(' ').toLowerCase();
        if (!hay.contains(_query.trim().toLowerCase())) return false;
      }
      return true;
    }).toList()
      // One rule for every day group: newest first by its time, and by the
      // order it was logged when two share a time. Days themselves run newest
      // first, so the list reads top to bottom, latest to earliest.
      ..sort((Entry a, Entry b) {
        final int byDate = b.date.compareTo(a.date);
        if (byDate != 0) return byDate;
        final int byTime = b.time.compareTo(a.time);
        if (byTime != 0) return byTime;
        return b.id.compareTo(a.id);
      });

    // group by date
    final List<String> days = <String>[];
    final Map<String, List<Entry>> byDay = <String, List<Entry>>{};
    for (final Entry e in rows) {
      if (!byDay.containsKey(e.date)) {
        byDay[e.date] = <Entry>[];
        days.add(e.date);
      }
      byDay[e.date]!.add(e);
    }

    return ListView(
      padding: EdgeInsets.only(bottom: 176 + bottomInset(context)),
      children: <Widget>[
        TopBar(title: t.activity, subtitle: t.entriesCount(rows.length), actions: <Widget>[SettingsButton(store: widget.store)]),
        const SizedBox(height: 4),
        MonthBar(label: periodLabel(d.month, d.settings.monthStart, ar: ar)),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.page),
          child: SearchField(
            hint: t.search,
            onChanged: (String v) => setState(() => _query = v),
          ),
        ),
        const SizedBox(height: 12),
        // Two pickers on one line, equal width: the account and the type. Chips
        // were already running off the screen at three accounts, and there will
        // be many more once the real account is connected.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.page),
          child: Row(
            children: <Widget>[
              Expanded(
                child: PickerField(
                  palette: p,
                  value: _accountLabel(d, t),
                  muted: _account == 0,
                  icon: Icons.account_balance_wallet_rounded,
                  onTap: () async {
                    final int? picked = await showPickerList(
                      context,
                      title: t.account,
                      options: <String>[
                        t.allAccounts,
                        for (final Account a in d.accounts) a.name,
                      ],
                      selected: _account,
                      p: p,
                      t: t,
                      ar: ar,
                      store: widget.store,
                    );
                    if (picked != null && mounted) {
                      setState(() => _account = picked);
                    }
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PickerField(
                  palette: p,
                  value: _typeLabel(t),
                  muted: _filter == 0,
                  icon: Icons.swap_vert_rounded,
                  onTap: () async {
                    final int? picked = await showPickerList(
                      context,
                      title: t.typeLabel,
                      options: <String>[
                        t.all,
                        t.expenses,
                        t.incomes,
                        t.transfers,
                      ],
                      selected: _filter,
                      p: p,
                      t: t,
                      ar: ar,
                      store: widget.store,
                    );
                    if (picked != null && mounted) {
                      setState(() => _filter = picked);
                    }
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.page, 14, Space.page, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  _filtered ? t.noResults : t.noEntries,
                  style: MoneyText.base(p, size: 13, color: p.ink2, height: 1.4, tracking: 0),
                ),
                if (!_filtered) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    t.noEntriesHint,
                    style: MoneyText.base(p, size: 12, color: p.ink2, height: 1.5, tracking: 0),
                  ),
                ],
              ],
            ),
          ),
        for (final String day in days)
          Container(
            margin: const EdgeInsets.fromLTRB(Space.page, 0, Space.page, Space.cardGap),
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            decoration: cardDecoration(p, radius: Radii.panel),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          _dayLabel(day, t),
                          style: MoneyText.label(p),
                        ),
                      ),
                    ],
                  ),
                ),
                for (int i = 0; i < byDay[day]!.length; i++)
                  MoneyRow(
                    title: _rowTitle(d, byDay[day]![i], ar, t),
                    sub: <String>[
                      d.categoryOf(byDay[day]![i].categoryId)?.name(ar) ?? '',
                      _accountName(d, byDay[day]![i].accountId),
                      byDay[day]![i].time,
                    ].where((String s) => s.isNotEmpty).join(' · '),
                    amount: formatMoney(byDay[day]![i].amount),
                    isIncome: byDay[day]![i].isIncome,
                    // A charge on a credit card says when it falls due, the
                    // same line the card's own row on Accounts shows.
                    note: _cardDue(d, byDay[day]![i], t),
                    // The category's own mark in its own colour where there is
                    // a category; a transfer keeps the arrow.
                    icon: d.categoryOf(byDay[day]![i].categoryId) == null
                        ? null
                        : categoryIcon(
                            d.categoryOf(byDay[day]![i].categoryId)!.icon.isNotEmpty
                                ? d.categoryOf(byDay[day]![i].categoryId)!.icon
                                : byDay[day]![i].categoryId,
                            categoryId: byDay[day]![i].categoryId,
                          ),
                    iconColor: d.categoryOf(byDay[day]![i].categoryId) == null
                        ? null
                        : categoryColor(byDay[day]![i].categoryId),
                    showTop: i > 0,
                    onTap: () async {
                      await showEntryPage(context, store: widget.store, entry: byDay[day]![i]);
                      if (mounted) setState(() {});
                    },
                  ),
              ],
            ),
          ),
      ],
    );
  }

  /// What the account picker shows: the chosen account, or all of them.
  String _accountLabel(MoneyData d, MoneyStrings t) {
    if (_account <= 0 || _account > d.accounts.length) return t.allAccounts;
    return d.accounts[_account - 1].name;
  }

  /// What the type picker shows: All, Expenses, Incomes or Transfers.
  String _typeLabel(MoneyStrings t) {
    switch (_types[_filter]) {
      case 'out':
        return t.expenses;
      case 'in':
        return t.incomes;
      case 'xfer':
        return t.transfers;
      default:
        return t.all;
    }
  }

  /// What a row is called. A repayment onto a card has no merchant and no
  /// category, so it is named for what it is, in the title position where a
  /// merchant name sits on every other row.
  String _rowTitle(MoneyData d, Entry e, bool ar, MoneyStrings t) {
    if (e.isTransfer) {
      final Account? to = d.accountOf(e.toAccountId);
      if (to != null && to.kind == 'card') return t.cardRepayment;
    }
    if (e.merchant.isNotEmpty) return e.merchant;
    return d.categoryOf(e.categoryId)?.name(ar) ?? '';
  }

  /// The due line for a charge made on a credit card: its own date plus the
  /// card's window. Empty for everything else, so only card charges carry it.
  String _cardDue(MoneyData d, Entry e, MoneyStrings t) {
    if (e.isIncome || e.isTransfer) return '';
    final Account? card = d.accountOf(e.accountId);
    if (card == null || card.kind != 'card') return '';
    if (d.cardRemainingFor(card, e) <= 0) return t.cardSettled;
    final DateTime due = d.dueDateFor(e, card);
    final String ymd =
        '${due.year.toString().padLeft(4, '0')}-${due.month.toString().padLeft(2, '0')}-${due.day.toString().padLeft(2, '0')}';
    return t.cardDueOn(shortDate(ymd, ar: t.ar));
  }

  String _accountName(MoneyData d, String id) {
    for (final Account a in d.accounts) {
      if (a.id == id) return a.name;
    }
    return '';
  }

  /// True when a search or a filter is on, so the empty state can say which of
  /// the two left nothing to show.
  bool get _filtered => _query.trim().isNotEmpty || _filter > 0 || _account > 0;

  /// A day header: "Yesterday" for the day before today, otherwise the day and
  /// the month in the reader's own language.
  String _dayLabel(String day, MoneyStrings t) {
    final DateTime now = DateTime.now();
    final DateTime y = now.subtract(const Duration(days: 1));
    final String yd = '${y.year}-${y.month.toString().padLeft(2, '0')}-${y.day.toString().padLeft(2, '0')}';
    if (day == yd) return t.yesterday;
    final List<String> parts = day.split('-');
    if (parts.length < 3) return day;
    final int m = int.parse(parts[1]);
    final int d = int.parse(parts[2]);
    final String name = (t.ar ? kMonthNamesAr : kMonthNames)[(m - 1).clamp(0, 11)];
    return '$d $name';
  }
}
