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
      if (e.month != d.month) return false;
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
        MonthBar(label: monthLabel(d.month, ar: ar)),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.page),
          child: SearchField(
            hint: t.search,
            onChanged: (String v) => setState(() => _query = v),
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.page),
          child: SegmentedFilter(
            options: <String>[t.all, t.expenses, t.incomes, t.transfers],
            index: _filter,
            onChanged: (int i) => setState(() => _filter = i),
          ),
        ),
        if (d.accounts.length > 1) ...<Widget>[
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.page),
            child: ChipRow(
              labels: <String>[t.allAccounts, for (final Account a in d.accounts) a.name],
              index: _account,
              onChanged: (int i) => setState(() => _account = i),
            ),
          ),
        ],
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
                      if (_dayOutCount(byDay[day]!) >= 2)
                        Text(
                          '-${formatMoney(_daySpend(byDay[day]!))}',
                          textDirection: TextDirection.ltr,
                          style: MoneyText.base(p, size: 12, w: FontWeight.w600, color: p.ink2, height: 1.2, tracking: 0).copyWith(
                            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                          ),
                        ),
                    ],
                  ),
                ),
                for (int i = 0; i < byDay[day]!.length; i++)
                  MoneyRow(
                    title: byDay[day]![i].merchant.isEmpty
                        ? (d.categoryOf(byDay[day]![i].categoryId)?.name(ar) ?? '')
                        : byDay[day]![i].merchant,
                    sub: <String>[
                      d.categoryOf(byDay[day]![i].categoryId)?.name(ar) ?? '',
                      _accountName(d, byDay[day]![i].accountId),
                      byDay[day]![i].time,
                    ].where((String s) => s.isNotEmpty).join(' · '),
                    amount: formatMoney(byDay[day]![i].amount),
                    isIncome: byDay[day]![i].isIncome,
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

  String _accountName(MoneyData d, String id) {
    for (final Account a in d.accounts) {
      if (a.id == id) return a.name;
    }
    return '';
  }

  /// A day header carries what the day cost, but only once the day holds two
  /// or more expenses: on a single-expense day the total would just repeat the
  /// row's own amount, so the header stays clean. Deliberate departure from the
  /// web app, which repeats it.
  double _daySpend(List<Entry> list) {
    double sum = 0;
    for (final Entry e in list) {
      if (e.type == 'out') sum += e.amount;
    }
    return sum;
  }

  int _dayOutCount(List<Entry> list) => list.where((Entry e) => e.type == 'out').length;

  bool get _filtered => _query.trim().isNotEmpty || _filter != 0 || _account != 0;

  String _dayLabel(String iso, MoneyStrings t) {
    final DateTime? parsed = DateTime.tryParse(iso);
    if (parsed == null) return iso;
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime day = DateTime(parsed.year, parsed.month, parsed.day);
    final int diff = today.difference(day).inDays;
    if (diff == 0) return t.today;
    if (diff == 1) return t.yesterday;
    final List<String> months = t.ar ? kMonthNamesAr : kMonthNames;
    return '${day.day} ${months[day.month - 1]}';
  }
}
