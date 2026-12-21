import 'package:flutter/material.dart';

import '../data/format.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../design/motion.dart';
import '../design/theme.dart';
import '../design/tokens.dart';

/// The rows the automation wrote before it was stopped from writing history.
/// It is offered once, on the first launch that can show it, because the only
/// record of which rows those are is the automation's own map on this phone -
/// nothing in the row itself says it came from a message.
Future<void> showAutoAddedSheet(BuildContext context, MoneyStore store) {
  final MoneyScope scope = MoneyScope.of(context);
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    // A sheet is a sheet on a desk too: it keeps a reading width and
    // sits in the middle of the window instead of running edge to edge.
    constraints: const BoxConstraints(maxWidth: 560),
    backgroundColor: Colors.transparent,
    sheetAnimationStyle: kSheetStyle,
    builder: (BuildContext ctx) => _AutoAddedSheet(
      store: store,
      p: scope.palette,
      t: scope.strings,
      ar: scope.strings.ar,
    ),
  );
}

class _AutoAddedSheet extends StatefulWidget {
  const _AutoAddedSheet({
    required this.store,
    required this.p,
    required this.t,
    required this.ar,
  });

  final MoneyStore store;
  final Palette p;
  final MoneyStrings t;
  final bool ar;

  @override
  State<_AutoAddedSheet> createState() => _AutoAddedSheetState();
}

class _AutoAddedSheetState extends State<_AutoAddedSheet> {
  bool _busy = false;

  String _accountName(String id) {
    for (final Account a in widget.store.data.accounts) {
      if (a.id == id) return a.name;
    }
    return '';
  }

  Future<void> _remove() async {
    final Palette p = widget.p;
    final MoneyStrings t = widget.t;
    final List<Entry> rows = widget.store.autoWrittenEntries;
    if (rows.isEmpty) return;
    final Set<String> accounts = <String>{
      for (final Entry e in rows) _accountName(e.accountId),
    }..removeWhere((String n) => n.isEmpty);
    final bool? yes = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        backgroundColor: p.sheet,
        title: Text(
          t.autoAddedRemoveTitle(rows.length),
          style: MoneyText.base(
            p,
            size: 16,
            w: FontWeight.w700,
            height: 1.25,
            tracking: 0,
          ),
        ),
        content: Text(
          t.autoAddedRemoveBody(accounts.join('، ')),
          style: MoneyText.base(
            p,
            size: 13,
            color: p.ink2,
            height: 1.45,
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
            child: Text(t.autoAddedRemove, style: TextStyle(color: p.neg)),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => _busy = true);
    final int removed = await widget.store.removeAutoWrittenEntries();
    if (!mounted) return;
    setState(() => _busy = false);
    widget.store.showToast(t.autoAddedDone(removed));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = widget.p;
    final MoneyStrings t = widget.t;
    final bool ar = widget.ar;
    final List<Entry> rows = widget.store.autoWrittenEntries;

    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        ),
        padding: EdgeInsets.fromLTRB(
          Space.page,
          12,
          Space.page,
          14 + MediaQuery.paddingOf(context).bottom,
        ),
        decoration: BoxDecoration(
          color: p.sheet,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          border: Border.all(color: p.ring),
        ),
        // The list scrolls; the two commands do not. They are in their final
        // place from the first frame, on every sheet in this app.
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
              t.autoAddedTitle(rows.length),
              style: MoneyText.base(
                p,
                size: 17,
                w: FontWeight.w700,
                height: 1.2,
                tracking: -0.01,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              t.autoAddedBody,
              style: MoneyText.base(
                p,
                size: 12,
                color: p.ink3,
                height: 1.45,
                tracking: 0,
              ),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  children: <Widget>[
                    for (final Entry e in rows)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        decoration: BoxDecoration(
                          border: Border(bottom: BorderSide(color: p.ring)),
                        ),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    e.merchant.isEmpty
                                        ? _accountName(e.accountId)
                                        : e.merchant,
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
                                    '${e.date} · ${_accountName(e.accountId)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: MoneyText.base(
                                      p,
                                      size: 11.5,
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
                              child: Text(
                                // The rows in this list can be in more than one
                                // currency - a message filed into a dollar
                                // wallet sits beside one filed into a pound
                                // account - so the figure says which it is.
                                '${e.isIncome ? '+' : '-'}${formatMoney(e.amount)} '
                                '${currencyLabel(widget.store.data.currencyOfAccount(e.accountId), ar)}',
                                style: MoneyText.base(
                                  p,
                                  size: 13,
                                  w: FontWeight.w700,
                                  color: e.isIncome ? p.pos : p.ink,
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
            ),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: GestureDetector(
                    onTap: _busy ? null : () => Navigator.of(context).pop(),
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
                        t.autoAddedKeep,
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
                    onTap: _busy ? null : _remove,
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      height: 46,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: p.neg,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        t.autoAddedRemove,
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
    );
  }
}
