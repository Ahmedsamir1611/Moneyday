import 'package:flutter/material.dart';

import '../data/entry_search.dart';
import '../data/format.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../design/account_state.dart';
import '../design/components.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';
import '../screens/entry_page.dart';
import 'web_frame.dart';

/// Activity on a window: the month's rows, grouped by day, behind one toolbar
/// that carries the search, the kind of row and the account - the three things
/// a list this long is actually filtered by.
class WebActivity extends StatefulWidget {
  const WebActivity({super.key, required this.store});

  final MoneyStore store;

  @override
  State<WebActivity> createState() => _WebActivityState();
}

class _WebActivityState extends State<WebActivity> {
  int _filter = 0;
  String _accountId = '';
  String _query = '';

  static const List<String> _types = <String>['all', 'out', 'in', 'xfer'];

  @override
  Widget build(BuildContext context) {
    final MoneyData d = widget.store.data;
    final Palette p = MoneyScope.of(context).palette;
    final MoneyStrings t = MoneyScope.of(context).strings;
    final bool ar = t.ar;
    final bool pending = accountPending(widget.store);

    final List<Entry> rows =
        d.entries.where((Entry e) {
            if (!d.inPeriod(d.month, e)) return false;
            if (_types[_filter] != 'all' && e.type != _types[_filter]) {
              return false;
            }
            if (_accountId.isNotEmpty) {
              if (e.accountId != _accountId && e.toAccountId != _accountId) {
                return false;
              }
            }
            if (_query.isNotEmpty) {
              final String hay = entrySearchText(
                d,
                e,
                accountName: d.accountOf(e.accountId)?.name ?? '',
              );
              if (!hay.contains(_query.trim().toLowerCase())) return false;
            }
            return true;
          }).toList()
          ..sort((Entry a, Entry b) {
            final int byDate = b.date.compareTo(a.date);
            if (byDate != 0) return byDate;
            final int byTime = b.time.compareTo(a.time);
            if (byTime != 0) return byTime;
            return b.id.compareTo(a.id);
          });

    final List<String> days = <String>[];
    final Map<String, List<Entry>> byDay = <String, List<Entry>>{};
    for (final Entry e in rows) {
      if (!byDay.containsKey(e.date)) {
        byDay[e.date] = <Entry>[];
        days.add(e.date);
      }
      byDay[e.date]!.add(e);
    }

    double income = 0;
    double spent = 0;
    for (final Entry e in rows) {
      if (e.isIncome) income += e.amount;
      if (!e.isIncome && !e.isTransfer) spent += e.amount;
    }

    final Widget toolbar = WebPanel(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints c) {
          final bool row = c.maxWidth >= 720;
          final List<Widget> parts = <Widget>[
            SizedBox(
              width: row ? 260 : null,
              child: SearchField(
                hint: t.search,
                onChanged: (String v) => setState(() => _query = v),
              ),
            ),
            SizedBox(
              width: row ? 300 : null,
              child: SegmentedControl(
                options: <String>[t.all, t.expense, t.incomeOne, t.transfer],
                index: _filter,
                onChanged: (int i) => setState(() => _filter = i),
              ),
            ),
            SizedBox(
              width: row ? 200 : null,
              child: PickerField(
                palette: p,
                value: _accountId.isEmpty
                    ? t.allAccounts
                    : (d.accountOf(_accountId)?.name ?? t.allAccounts),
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
                    selected: _accountId.isEmpty
                        ? 0
                        : d.accounts.indexWhere(
                                (Account a) => a.id == _accountId,
                              ) +
                              1,
                    p: p,
                    t: t,
                    ar: ar,
                    store: widget.store,
                  );
                  if (picked != null && mounted) {
                    setState(
                      () => _accountId = picked <= 0 || picked > d.accounts.length
                          ? ''
                          : d.accounts[picked - 1].id,
                    );
                  }
                },
              ),
            ),
          ];
          if (!row) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (int i = 0; i < parts.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(height: 10),
                  parts[i],
                ],
              ],
            );
          }
          return Row(
            children: <Widget>[
              parts[0],
              const SizedBox(width: 10),
              parts[1],
              const SizedBox(width: 10),
              parts[2],
              const Spacer(),
              Text(
                t.entriesCount(rows.length),
                style: MoneyText.base(
                  p,
                  size: 12,
                  color: p.ink3,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
            ],
          );
        },
      ),
    );

    final Widget summary = Row(
      children: <Widget>[
        Expanded(
          child: _Figure(
            label: t.income,
            value: formatMoney(income),
            color: p.pos,
            p: p,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _Figure(
            label: t.spent,
            value: formatMoney(spent),
            color: p.neg,
            p: p,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _Figure(
            label: t.balance,
            value: formatMoney(income - spent),
            color: p.ink,
            p: p,
          ),
        ),
      ],
    );

    return WebPage(
      monthLabel: periodLabel(d.month, d.settings.monthStart, ar: ar),
      onPrev: () => widget.store.shiftMonth(-1),
      onNext: () => widget.store.shiftMonth(1),
      title: t.activity,
      subtitle: t.entriesCount(rows.length),
      children: <Widget>[
        if (pending)
          WebCard(title: t.activity, child: WebNote(t.loading))
        else ...<Widget>[
          summary,
          const SizedBox(height: 16),
          toolbar,
          const SizedBox(height: 16),
          WebPanel(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 10),
            child: days.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 22),
                    child: Center(
                      child: WebNote(t.noEntries),
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (final String day in days) ...<Widget>[
                        Padding(
                          padding: const EdgeInsets.only(top: 14, bottom: 2),
                          child: Row(
                            children: <Widget>[
                              Text(
                                shortDate(day, ar: ar),
                                style: MoneyText.base(
                                  p,
                                  size: 11,
                                  w: FontWeight.w600,
                                  color: p.ink3,
                                  height: 1.2,
                                  tracking: 0.04,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                formatMoney(
                                  byDay[day]!.fold<double>(
                                    0,
                                    (double a, Entry e) =>
                                        a + (e.isIncome ? 0 : e.amount),
                                  ),
                                ),
                                style: MoneyText.base(
                                  p,
                                  size: 11,
                                  w: FontWeight.w600,
                                  color: p.ink3,
                                  height: 1.2,
                                  tracking: 0,
                                ),
                              ),
                            ],
                          ),
                        ),
                        for (int i = 0; i < byDay[day]!.length; i++)
                          MoneyRow(
                            title: entryRowTitle(d, byDay[day]![i], t),
                            sub: <String>[
                              byDay[day]![i].merchant,
                              entryAccountLine(d, byDay[day]![i], t),
                              formatTime(byDay[day]![i].time, ar: ar),
                            ].where((String s) => s.isNotEmpty).join(' · '),
                            amount:
                                '${formatMoney(byDay[day]![i].amount)} ${currencyLabel(d.currencyOfAccount(byDay[day]![i].accountId), ar)}',
                            isIncome: byDay[day]![i].isIncome,
                            neutral: byDay[day]![i].isTransfer,
                            uploading: widget.store.rowUploading(
                              'entries',
                              byDay[day]![i].id,
                            ),
                            icon: byDay[day]![i].isTransfer
                                ? null
                                : d.categoryOf(byDay[day]![i].categoryId) == null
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
                            iconColor: byDay[day]![i].isTransfer
                                ? null
                                : d.categoryOf(byDay[day]![i].categoryId) == null
                                ? null
                                : categoryColor(byDay[day]![i].categoryId),
                            showTop: i > 0,
                            onTap: () => showEntryPage(
                              context,
                              store: widget.store,
                              entry: byDay[day]![i],
                            ),
                          ),
                      ],
                    ],
                  ),
          ),
        ],
      ],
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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: MoneyText.base(
              p,
              size: 19,
              w: FontWeight.w600,
              color: color,
              height: 1.15,
              tracking: -0.01,
            ),
          ),
        ],
      ),
    );
  }
}
