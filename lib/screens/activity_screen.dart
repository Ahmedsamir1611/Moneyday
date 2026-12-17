import 'package:flutter/material.dart';

import '../data/format.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../design/components.dart';
import '../design/motion.dart';
import '../design/theme.dart';
import '../design/docked_bar.dart';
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
    if (reviewSelectFirst) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final List<Entry> rows = widget.store.data.monthEntries;
        if (rows.isEmpty) return;
        setState(() => _selected.add(rows.first.id));
      });
    }
    if (reviewEntrySheet.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted)
          showEntryPage(context, store: widget.store, type: reviewEntrySheet);
      });
    }
  }

  int _filter = 0; // 0 all, 1 out, 2 in, 3 xfer

  /// Rows ticked for a multi-delete. Empty means he is not selecting.
  final Set<int> _selected = <int>{};

  /// Rows the ledger has already dropped, kept for the length of their exit
  /// animation and nothing more. They are copies held in memory: the list is
  /// built from the ledger, so if this map were never emptied the screen would
  /// still be right, it would only lose a fade.
  final Map<int, Entry> _gone = <int, Entry>{};

  bool get _selecting => _selected.isNotEmpty;

  /// The account the list is filtered to, by id rather than by position: an
  /// index moves when an account is added or deleted, and the filter would then
  /// quietly point at a different account.
  String _accountId = ''; // empty = all accounts
  String _query = '';

  static const List<String> _types = <String>['all', 'out', 'in', 'xfer'];

  @override
  void dispose() {
    // The selection bar is gone with the screen, so the shell's add button
    // must not stay hidden for a bar that no longer exists.
    dockedBarVisible.value = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The shell reads this to hide its add button: the selection bar is the
    // only thing at the bottom while rows are ticked. Set after the frame so a
    // rebuild of the shell never happens during this one.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      dockedBarVisible.value = _selecting;
    });
    final MoneyScope scope = MoneyScope.of(context);
    final Palette p = scope.palette;
    final MoneyStrings t = scope.strings;
    final MoneyData d = widget.store.data;
    final bool ar = t.ar;

    final List<Entry> rows =
        d.entries.where((Entry e) {
            if (!d.inPeriod(d.month, e)) return false;
            if (_types[_filter] != 'all' && e.type != _types[_filter])
              return false;
            if (_accountId.isNotEmpty) {
              if (e.accountId != _accountId && e.toAccountId != _accountId)
                return false;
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
    // Rows on their way out are drawn in the place they were, until their exit
    // finishes. They are never in the ledger at this point.
    for (final Entry e in _gone.values) {
      if (rows.any((Entry r) => r.id == e.id)) continue;
      rows.add(e);
    }
    if (_gone.isNotEmpty) {
      rows.sort((Entry a, Entry b) {
        final int byDate = b.date.compareTo(a.date);
        if (byDate != 0) return byDate;
        final int byTime = b.time.compareTo(a.time);
        if (byTime != 0) return byTime;
        return b.id.compareTo(a.id);
      });
    }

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

    return Stack(
      children: <Widget>[
        ListView(
          padding: EdgeInsets.only(
            bottom: 176 + bottomInset(context) + (_selecting ? 84 : 0),
          ),
          children: <Widget>[
            TopBar(
              title: t.activity,
              subtitle: t.entriesCount(rows.length),
              actions: <Widget>[SettingsButton(store: widget.store)],
            ),
            const SizedBox(height: 4),
            MonthBar(
              label: periodLabel(d.month, d.settings.monthStart, ar: ar),
            ),
            if (_selecting) ...<Widget>[
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.page),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        t.selectedCount(_selected.length),
                        style: MoneyText.base(
                          p,
                          size: 13,
                          w: FontWeight.w700,
                          color: p.ink,
                          height: 1.2,
                          tracking: 0,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => setState(() {
                        if (_selected.length == rows.length) {
                          _selected.clear();
                        } else {
                          _selected
                            ..clear()
                            ..addAll(rows.map((Entry e) => e.id));
                        }
                      }),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        child: Text(
                          t.selectAll,
                          style: MoneyText.base(
                            p,
                            size: 12.5,
                            w: FontWeight.w600,
                            color: p.accentText,
                            height: 1.2,
                            tracking: 0,
                          ),
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: _selected.isEmpty
                          ? null
                          : () => _deleteSelected(p, t),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        child: Icon(
                          Icons.delete_outline_rounded,
                          size: 20,
                          color: p.neg,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => setState(_selected.clear),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 6,
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: p.ink3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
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
                      muted: _accountId.isEmpty,
                      icon: Icons.account_balance_wallet_rounded,
                      onTap: () async {
                        final int? picked = await showPickerList(
                          context,
                          title: t.account,
                          options: <String>[
                            t.allAccounts,
                            for (final Account a in d.accounts) a.name,
                          ],
                          selected: _accountIndex(d),
                          p: p,
                          t: t,
                          ar: ar,
                          store: widget.store,
                        );
                        if (picked != null && mounted) {
                          setState(
                            () => _accountId =
                                picked <= 0 || picked > d.accounts.length
                                ? ''
                                : d.accounts[picked - 1].id,
                          );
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
                padding: const EdgeInsets.fromLTRB(
                  Space.page,
                  14,
                  Space.page,
                  6,
                ),
                child: FadeIn(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        _filtered ? t.noResults : t.noEntries,
                        style: MoneyText.base(
                          p,
                          size: 13,
                          color: p.ink2,
                          height: 1.4,
                          tracking: 0,
                        ),
                      ),
                      if (!_filtered) ...<Widget>[
                        const SizedBox(height: 6),
                        Text(
                          t.noEntriesHint,
                          style: MoneyText.base(
                            p,
                            size: 12,
                            color: p.ink2,
                            height: 1.5,
                            tracking: 0,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            for (final String day in days)
              Container(
                margin: const EdgeInsets.fromLTRB(
                  Space.page,
                  0,
                  Space.page,
                  Space.cardGap,
                ),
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
                      _LeavingRow(
                        leaving: _gone.containsKey(byDay[day]![i].id),
                        child: MoneyRow(
                          title: _rowTitle(d, byDay[day]![i], ar, t),
                          sub: <String>[
                            byDay[day]![i].merchant,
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
                                  d
                                          .categoryOf(
                                            byDay[day]![i].categoryId,
                                          )!
                                          .icon
                                          .isNotEmpty
                                      ? d
                                            .categoryOf(
                                              byDay[day]![i].categoryId,
                                            )!
                                            .icon
                                      : byDay[day]![i].categoryId,
                                  categoryId: byDay[day]![i].categoryId,
                                ),
                          iconColor:
                              d.categoryOf(byDay[day]![i].categoryId) == null
                              ? null
                              : categoryColor(byDay[day]![i].categoryId),
                          showTop: i > 0,
                          selected: _selected.contains(byDay[day]![i].id),
                          onLongPress: () => _rowMenu(p, t, byDay[day]![i]),
                          onTap: () async {
                            if (_selecting) {
                              setState(() {
                                final int id = byDay[day]![i].id;
                                if (!_selected.remove(id)) _selected.add(id);
                              });
                              return;
                            }
                            await showEntryPage(
                              context,
                              store: widget.store,
                              entry: byDay[day]![i],
                            );
                            if (mounted) setState(() {});
                          },
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
        // The selection bar is docked, not scrolled: it sits above the tab bar
        // for as long as rows are ticked, so the actions are reachable whatever
        // part of the month he is looking at.
        if (_selecting)
          Positioned(
            left: 0,
            right: 0,
            bottom: 96 + bottomInset(context),
            // The bar rises into place rather than appearing, and it is in its
            // final position from the first frame of that rise: nothing under
            // it moves, and nothing waits for the animation.
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: 1),
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              builder: (BuildContext c, double v, Widget? child) => Opacity(
                opacity: v,
                child: Transform.translate(
                  offset: Offset(0, 14 * (1 - v)),
                  child: child,
                ),
              ),
              child: Center(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: Space.page),
                  padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: p.ring),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.28),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          t.selectedCount(_selected.length),
                          style: MoneyText.base(
                            p,
                            size: 13,
                            w: FontWeight.w700,
                            color: p.ink,
                            height: 1.2,
                            tracking: 0,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: () => setState(() {
                          if (_selected.length == rows.length) {
                            _selected.clear();
                          } else {
                            _selected
                              ..clear()
                              ..addAll(rows.map((Entry e) => e.id));
                          }
                        }),
                        behavior: HitTestBehavior.opaque,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 8,
                          ),
                          child: Text(
                            t.selectAll,
                            style: MoneyText.base(
                              p,
                              size: 12.5,
                              w: FontWeight.w600,
                              color: p.accentText,
                              height: 1.2,
                              tracking: 0,
                            ),
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: _selected.isEmpty
                            ? null
                            : () => _deleteSelected(p, t),
                        behavior: HitTestBehavior.opaque,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 8,
                          ),
                          child: Icon(
                            Icons.delete_outline_rounded,
                            size: 20,
                            color: p.neg,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: () => setState(_selected.clear),
                        behavior: HitTestBehavior.opaque,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 8,
                          ),
                          child: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: p.ink3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// A press and hold on a row: edit it, delete it, or start picking several.
  Future<void> _rowMenu(Palette p, MoneyStrings t, Entry entry) async {
    if (_selecting) {
      setState(() {
        if (!_selected.remove(entry.id)) _selected.add(entry.id);
      });
      return;
    }
    final String? pick = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: p.sheet,
      sheetAnimationStyle: kSheetStyle,
      builder: (BuildContext ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              leading: Icon(Icons.edit_rounded, color: p.ink2),
              title: Text(
                t.editEntryLabel,
                style: MoneyText.base(
                  p,
                  size: 14,
                  w: FontWeight.w600,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
              onTap: () => Navigator.of(ctx).pop('edit'),
            ),
            ListTile(
              leading: Icon(Icons.delete_outline_rounded, color: p.neg),
              title: Text(
                t.delete,
                style: MoneyText.base(
                  p,
                  size: 14,
                  w: FontWeight.w600,
                  color: p.neg,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
              onTap: () => Navigator.of(ctx).pop('delete'),
            ),
            ListTile(
              leading: Icon(Icons.checklist_rounded, color: p.ink2),
              title: Text(
                t.selectAll,
                style: MoneyText.base(
                  p,
                  size: 14,
                  w: FontWeight.w600,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
              onTap: () => Navigator.of(ctx).pop('select'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || pick == null) return;
    if (pick == 'edit') {
      await showEntryPage(context, store: widget.store, entry: entry);
      if (mounted) setState(() {});
    } else if (pick == 'delete') {
      final String? error = await widget.store.deleteEntryEverywhere(entry.id);
      if (!mounted) return;
      setState(() {});
      widget.store.showToast(error ?? t.deletedToast);
    } else if (pick == 'select') {
      setState(() => _selected.add(entry.id));
    }
  }

  /// Deletes every ticked row in one write, and says what went.
  Future<void> _deleteSelected(Palette p, MoneyStrings t) async {
    final int count = _selected.length;
    final List<int> ids = _selected.toList();
    // The rows as they looked a moment ago, so the exit has something to draw.
    // The delete below is what actually removes them; this is only a picture.
    final List<Entry> leaving = <Entry>[
      for (final Entry e in widget.store.data.entries)
        if (ids.contains(e.id)) e,
    ];
    setState(() {
      for (final Entry e in leaving) {
        _gone[e.id] = e;
      }
    });
    final String? error = await widget.store.deleteEntriesEverywhere(ids);
    if (!mounted) return;
    setState(_selected.clear);
    widget.store.showToast(error ?? t.deletedMany(count));
    _releaseGone(ids);
  }

  /// Lets the exit finish, then forgets the copies. A failure here leaves the
  /// ledger untouched and only costs the fade.
  void _releaseGone(List<int> ids) {
    Future<void>.delayed(const Duration(milliseconds: 260), () {
      if (!mounted) return;
      setState(() {
        for (final int id in ids) {
          _gone.remove(id);
        }
      });
    });
  }

  /// What the account picker shows: the chosen account, or all of them.
  int _accountIndex(MoneyData d) {
    if (_accountId.isEmpty) return 0;
    final int i = d.accounts.indexWhere((Account a) => a.id == _accountId);
    return i < 0 ? 0 : i + 1;
  }

  String _accountLabel(MoneyData d, MoneyStrings t) {
    final int at = _accountIndex(d);
    if (at <= 0) return t.allAccounts;
    return d.accounts[at - 1].name;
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
    // The category names the row, the way he reads his own list: "Groceries",
    // then "Carrefour · CIB · 19:40" underneath. The merchant is a detail, not
    // the title, and a row with no merchant still has its category to be called
    // by.
    final Category? cat = d.categoryOf(e.categoryId);
    if (cat != null && cat.name(ar).isNotEmpty) return cat.name(ar);
    if (e.merchant.isNotEmpty) return e.merchant;
    if (e.description.isNotEmpty) return e.description;
    if (e.isTransfer) return t.transfer;
    if (e.isIncome) return t.income;
    return t.expense;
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
  bool get _filtered =>
      _query.trim().isNotEmpty || _filter > 0 || _accountId.isNotEmpty;

  /// A day header: "Yesterday" for the day before today, otherwise the day and
  /// the month in the reader's own language.
  String _dayLabel(String day, MoneyStrings t) {
    final DateTime now = DateTime.now();
    final DateTime y = now.subtract(const Duration(days: 1));
    final String yd =
        '${y.year}-${y.month.toString().padLeft(2, '0')}-${y.day.toString().padLeft(2, '0')}';
    if (day == yd) return t.yesterday;
    final List<String> parts = day.split('-');
    if (parts.length < 3) return day;
    final int m = int.parse(parts[1]);
    final int d = int.parse(parts[2]);
    final String name = (t.ar
        ? kMonthNamesAr
        : kMonthNames)[(m - 1).clamp(0, 11)];
    return '$d $name';
  }
}

/// A row that is leaving: it collapses and fades where it stood. The ledger has
/// already dropped the row before this runs, so nothing here can bring it back
/// or keep it: when the animation is over the copy is forgotten.
class _LeavingRow extends StatefulWidget {
  const _LeavingRow({required this.leaving, required this.child});

  final bool leaving;
  final Widget child;

  @override
  State<_LeavingRow> createState() => _LeavingRowState();
}

class _LeavingRowState extends State<_LeavingRow>
    with SingleTickerProviderStateMixin {
  // Zero means "standing at full height": the exit animates from 0 to 1, so a
  // row that is not leaving must sit at 0 or it would be drawn collapsed.
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );

  @override
  void initState() {
    super.initState();
    if (widget.leaving) _c.forward();
  }

  @override
  void didUpdateWidget(_LeavingRow old) {
    super.didUpdateWidget(old);
    if (widget.leaving && !old.leaving) _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (BuildContext c, Widget? child) {
        final double v = Curves.easeOutCubic.transform(_c.value);
        return ClipRect(
          child: Align(
            heightFactor: 1 - v,
            alignment: Alignment.topCenter,
            child: Opacity(opacity: 1 - v, child: child),
          ),
        );
      },
      child: widget.child,
    );
  }
}
