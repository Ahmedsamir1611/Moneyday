import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/sms_inbox.dart';
import '../data/sms_ledger.dart';
import '../data/sms_parse.dart';
import '../data/store.dart';
import '../data/format.dart';
import '../design/motion.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';
import '../review.dart';

Future<void> showAutomationPage(BuildContext context, {required MoneyStore store}) {
  return Navigator.of(context).push(
    appPageRoute<void>(
      Directionality(
        textDirection: MoneyStrings(store.uiLang).ar ? TextDirection.rtl : TextDirection.ltr,
        child: _AutomationPage(store: store),
      ),
    ),
  );
}

class _AutomationPage extends StatefulWidget {
  const _AutomationPage({required this.store});
  final MoneyStore store;

  @override
  State<_AutomationPage> createState() => _AutomationPageState();
}

/// The sender an account's own keys point at, and how many messages they
/// caught. Discovered from the inbox, never typed by him.
class _AccountDiscovery {
  const _AccountDiscovery(this.sender, this.count);
  final String sender;
  final int count;
}

class _AutomationPageState extends State<_AutomationPage> {
  /// Running is the state the page opens on: automation is on unless he stops
  /// it. It is a switch here, not a stored preference, until the device side
  /// owns it.
  bool _running = true;

  bool _reading = false;

  /// What the messages on this phone say about the accounts he already has:
  /// the sender each account's own keys point at, and how many messages that
  /// account's keys caught. Accounts seed the discovery; he never types a
  /// sender name before the app has looked.
  Map<String, _AccountDiscovery> _discovered = <String, _AccountDiscovery>{};

  Future<void> _discover() async {
    if (widget.store.data.accounts.isEmpty) return;
    await SmsInbox.refreshPermission();
    if (!SmsInbox.granted) return;
    final List<SmsMessage> inbox = await SmsInbox.readNow(limit: 800);
    if (inbox.isEmpty || !mounted) return;
    final Map<String, Map<String, int>> perAccount = <String, Map<String, int>>{};
    for (final SmsMessage m in inbox) {
      final AccountMatch match = widget.store.data.matchAccount('${m.address} ${m.body}');
      final Account? a = match.account;
      if (a == null) continue;
      final Map<String, int> bySender = perAccount.putIfAbsent(a.id, () => <String, int>{});
      bySender[m.address] = (bySender[m.address] ?? 0) + 1;
    }
    final Map<String, _AccountDiscovery> found = <String, _AccountDiscovery>{};
    for (final MapEntry<String, Map<String, int>> e in perAccount.entries) {
      String bestSender = '';
      int bestCount = 0;
      for (final MapEntry<String, int> s in e.value.entries) {
        if (s.value > bestCount) {
          bestCount = s.value;
          bestSender = s.key;
        }
      }
      if (bestSender.isNotEmpty) found[e.key] = _AccountDiscovery(bestSender, bestCount);
    }
    if (!mounted) return;
    setState(() => _discovered = found);
  }

  @override
  void initState() {
    super.initState();
    _read();
    _discover();
    if (reviewImport.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final Palette p = widget.store.lightTheme ? Palette.light : Palette.dark;
        _openImport(p, MoneyStrings(widget.store.uiLang), step: reviewImport == 'senders' ? 1 : 0);
      });
    }
  }

  Future<void> _read() async {
    setState(() => _reading = true);
    await SmsInbox.refreshPermission();
    if (SmsInbox.granted) {
      final List<SmsMessage> got = await SmsInbox.readNow();
      // The same call the device side makes: what it reads goes through the
      // one pipeline, which writes what it understands and holds what it does
      // not.
      final SmsIngestReport report = await widget.store.ingestSms(got);
      if (!mounted) return;
      setState(() => _reading = false);
      if (report.total > 0) widget.store.showToast(MoneyStrings(widget.store.uiLang).smsReport(report.written, report.held));
      return;
    }
    if (!mounted) return;
    setState(() => _reading = false);
  }

  Future<void> _allow() async {
    await SmsInbox.ask();
    await _read();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.store,
      builder: (BuildContext ctx, Widget? _) {
        final Palette p = widget.store.lightTheme ? Palette.light : Palette.dark;
        final MoneyStrings t = MoneyStrings(widget.store.uiLang);
        return Directionality(
          textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: CanvasBackground(
              spec: p.canvasSpec,
              child: MoneyScope(
                palette: p,
                strings: t,
                rtl: t.ar,
                store: widget.store,
                child: _body(p, t, context),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _body(Palette p, MoneyStrings t, BuildContext context) {
    final List<HeldSms> held = widget.store.sms.held;
    return ListView(
      padding: EdgeInsets.fromLTRB(Space.page, MediaQuery.of(context).padding.top + 10, Space.page, 28 + bottomInset(context)),
      children: <Widget>[
        Row(
          children: <Widget>[
            GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              behavior: HitTestBehavior.opaque,
              child: Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: p.surface2, shape: BoxShape.circle, border: Border.all(color: p.ring)),
                child: Icon(Icons.arrow_back_rounded, size: 18, color: p.ink2),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(t.autoTitle, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: MoneyText.base(p, size: 16, w: FontWeight.w700, height: 1.2, tracking: -0.01)),
            ),
          ],
        ),
        const SizedBox(height: 18),
        // One card about permission, not two: without it there is no state to
        // report and nothing to switch, so the permission line and its button
        // are the whole card.
        if (!SmsInbox.granted) ...<Widget>[
          _permission(p, t),
        ] else ...<Widget>[
          _status(p, t),
          const SizedBox(height: 10),
          _smsStatus(p, t),
        ],
        const SizedBox(height: 18),
        // The linkage: which accounts it reads from, and which sender feeds
        // each one. This is the same model the Accounts list draws, seen from
        // the reading side. It is not a log of what was written.
        Text(t.autoAccounts.toUpperCase(), style: MoneyText.label(p)),
        const SizedBox(height: 10),
        _accounts(p, t),
        const SizedBox(height: 20),
        if (held.isNotEmpty) ...<Widget>[
          _queue(p, t, held, context),
          const SizedBox(height: 20),
        ] else ...<Widget>[
          _quietQueue(p, t),
          const SizedBox(height: 20),
        ],
        Text(t.autoImportTitle.toUpperCase(), style: MoneyText.label(p)),
        const SizedBox(height: 10),
        _import(p, t),
      ],
    );
  }

  /// First thing on the page: whether it is running, and the way to stop it.
  Widget _status(Palette p, MoneyStrings t) {
    // Without the permission there is nothing running, so the card says that
    // instead of claiming a state it cannot be in. The switch only exists once
    // there is something to switch.
    final bool allowed = SmsInbox.granted;
    final bool running = allowed && _running;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      decoration: BoxDecoration(
        color: running ? p.accentWash : p.surface,
        borderRadius: BorderRadius.circular(Radii.panel),
        border: Border.all(color: running ? p.accentLine : p.ring, width: running ? 1.4 : 1),
      ),
      child: Row(
        children: <Widget>[
          if (running)
            PulseDot(color: kAccent)
          else
            Container(width: 9, height: 9, decoration: BoxDecoration(shape: BoxShape.circle, color: p.ink3)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  !allowed ? t.autoNeedsPermission : (running ? t.autoRunning : t.autoPaused),
                  style: MoneyText.base(p, size: 15.5, w: FontWeight.w700, height: 1.2, tracking: -0.02),
                ),
                const SizedBox(height: 3),
                Text(
                  !allowed ? t.autoNeedsPermissionSub : (running ? t.autoRunningSub : t.autoPausedSub),
                  style: MoneyText.base(p, size: 11.5, w: FontWeight.w500, color: p.ink2, height: 1.2, tracking: 0),
                ),
              ],
            ),
          ),
          if (allowed) ...<Widget>[
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () => setState(() => _running = !_running),
              behavior: HitTestBehavior.opaque,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                  color: running ? p.surface2 : kAccent,
                  borderRadius: BorderRadius.circular(Radii.control),
                  border: Border.all(color: running ? p.ring : kAccent),
                ),
                child: Text(running ? t.autoStop : t.autoStart,
                    style: MoneyText.base(p, size: 12.5, w: FontWeight.w700, height: 1.1, tracking: 0, color: running ? p.ink : Colors.white)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// One row per account the automation writes into, with the senders behind
  /// it. An account it made from a message carries the same "from messages"
  /// mark the Accounts list gives it.
  Widget _accounts(Palette p, MoneyStrings t) {
    final List<SmsSource> sources = widget.store.sms.sources;
    if (sources.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(Radii.panel),
          border: Border.all(color: p.ring),
        ),
        child: Row(
          children: <Widget>[
            Icon(Icons.account_balance_rounded, size: 17, color: p.ink3),
            const SizedBox(width: 9),
            Expanded(
              child: Text(t.autoAccountsEmpty,
                  style: MoneyText.base(p, size: 12.5, w: FontWeight.w500, color: p.ink3, height: 1.2, tracking: 0)),
            ),
          ],
        ),
      );
    }

    // One account can be fed by more than one sender, so the senders are
    // gathered per account rather than one row per sender.
    // Every account he has, not only the ones a sender already writes into:
    // an account he just added is exactly the one he expects to see here.
    final Map<String, List<SmsSource>> byAccount = <String, List<SmsSource>>{};
    for (final Account a in widget.store.data.accounts) {
      byAccount[a.id] = <SmsSource>[];
    }
    for (final SmsSource src in sources) {
      byAccount.putIfAbsent(src.accountId, () => <SmsSource>[]).add(src);
    }

    final List<Widget> rows = <Widget>[];
    for (final MapEntry<String, List<SmsSource>> e in byAccount.entries) {
      final int i = widget.store.data.accounts.indexWhere((Account a) => a.id == e.key);
      if (i < 0) continue;
      final Account a = widget.store.data.accounts[i];
      final _AccountDiscovery? seen = _discovered[a.id];
      // The sender is only worth printing where it says something the account's
      // own name does not: printing "CIB" under "CIB" is the same name twice.
      // The sender id as it arrives, shown only where it says something the
      // account's own name does not: printing "CIB" under "CIB" is one name
      // twice. Where he renamed the account, the sender is the new fact.
      final List<String> senders = e.value
          .map((SmsSource s) => s.sender.toUpperCase())
          .where((String n) => n.toLowerCase() != a.name.toLowerCase())
          .toSet()
          .toList();
      if (rows.isNotEmpty) rows.add(Divider(height: 1, color: p.ring));
      rows.add(Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          children: <Widget>[
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: p.surface2, borderRadius: BorderRadius.circular(10), border: Border.all(color: p.ring)),
              child: a.icon.startsWith('assets/')
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: Image.asset(a.icon, width: 22, height: 22, fit: BoxFit.contain),
                    )
                  : Icon(a.kind == 'wallet' ? Icons.account_balance_wallet_rounded : Icons.account_balance_rounded,
                      size: 17, color: p.ink2),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(a.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: MoneyText.base(p, size: 13.5, w: FontWeight.w600, height: 1.2, tracking: -0.01)),
                      ),
                      if (e.value.any((SmsSource s) => s.created)) ...<Widget>[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: p.accentWash, borderRadius: BorderRadius.circular(6)),
                          child: Text(t.fromMessages,
                              style: MoneyText.base(p, size: 9.5, w: FontWeight.w700, color: p.accentText, height: 1.1, tracking: 0)),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    seen != null
                        ? '${seen.sender} · ${t.smsCount(seen.count)}'
                        : (senders.isNotEmpty ? '${senders.join(', ')} · ${_kindLabel(t, a.kind)}' : t.autoNoSenderYet),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MoneyText.base(p, size: 10.5, w: FontWeight.w500, color: p.ink3, height: 1.15, tracking: 0),
                  ),
                ],
              ),
            ),
            if (seen != null && !senders.contains(seen.sender.toUpperCase())) ...<Widget>[
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () async {
                  await widget.store.linkSender(seen.sender, a.id);
                  if (mounted) setState(() {});
                },
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(color: p.accentWash, borderRadius: BorderRadius.circular(9)),
                  child: Text(t.autoLinkSender,
                      style: MoneyText.base(p, size: 10.5, w: FontWeight.w700, color: p.accentText, height: 1.1, tracking: 0)),
                ),
              ),
            ] else if (senders.isNotEmpty) ...<Widget>[
              const SizedBox(width: 8),
              Text(senders.join(', '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textDirection: TextDirection.ltr,
                  style: MoneyText.base(p, size: 11, w: FontWeight.w600, color: p.ink3, height: 1.15, tracking: 0)),
            ],
          ],
        ),
      ));
    }
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(Radii.panel),
        border: Border.all(color: p.ring),
      ),
      child: Column(children: rows),
    );
  }

  Future<void> _openImport(Palette p, MoneyStrings t, {int step = 0}) async {
    final bool? ran = await showModalBottomSheet<bool>(
      useSafeArea: true,
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) => Directionality(
        textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
        child: _ImportSheet(store: widget.store, p: p, t: t, step: step),
      ),
    );
    if (ran == true) widget.store.showToast(t.autoImportToast);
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

  /// The one card for a device that has not allowed reading yet: the state, one
  /// sentence about it, and the button that changes it.
  Widget _permission(Palette p, MoneyStrings t) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 13, 13, 13),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(Radii.panel),
        border: Border.all(color: p.ring),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.sms_failed_rounded, size: 18, color: p.ink3),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(t.autoNeedsPermission,
                    style: MoneyText.base(p, size: 14.5, w: FontWeight.w700, height: 1.2, tracking: -0.02)),
                const SizedBox(height: 3),
                Text(t.autoNeedsPermissionSub,
                    style: MoneyText.base(p, size: 11.5, w: FontWeight.w500, color: p.ink2, height: 1.25, tracking: 0)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: _allow,
            behavior: HitTestBehavior.opaque,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(color: kAccent, borderRadius: BorderRadius.circular(Radii.control)),
              child: Text(t.smsEnable,
                  style: MoneyText.base(p, size: 12, w: FontWeight.w700, color: Colors.white, height: 1.1, tracking: 0)),
            ),
          ),
        ],
      ),
    );
  }

  /// What the phone says, in his words: whether it may read messages, when it
  /// last looked, and how many it got. This is the line that turns "it did not
  /// work" into something he can read back to us.
  Widget _smsStatus(Palette p, MoneyStrings t) {
    // Only drawn once reading is allowed, so it never repeats the permission
    // card above it.
    final DateTime? last = SmsInbox.lastCheck;
    final String when = last == null
        ? t.smsNever
        : '${last.hour.toString().padLeft(2, '0')}:${last.minute.toString().padLeft(2, '0')}';
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
      decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(Radii.panel), border: Border.all(color: p.ring)),
      child: Row(
        children: <Widget>[
          Icon(Icons.sms_rounded, size: 18, color: p.ink2),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(t.smsGranted,
                    style: MoneyText.base(p, size: 12.5, w: FontWeight.w600, height: 1.2, tracking: -0.01)),
                const SizedBox(height: 3),
                Text(
                  _reading ? t.smsReading : '${t.smsLastCheck(when)} · ${t.smsCount(SmsInbox.readCount)}',
                  style: MoneyText.base(p, size: 10.5, w: FontWeight.w500, color: p.ink3, height: 1.25, tracking: 0),
                ),
                if (!_reading && last != null) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    SmsInbox.scannedCount == 0
                        ? (SmsInbox.channelAnswered ? t.smsNothingAtAll : t.smsNoPermissionAtRead)
                        : '${t.smsScanLine(SmsInbox.scannedCount, SmsInbox.readCount)} · ${t.smsSkipped(SmsInbox.otpDropped, SmsInbox.noAmountCount)}',
                    style: MoneyText.base(p, size: 10.5, w: FontWeight.w500, color: p.ink3, height: 1.3, tracking: 0),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// When the queue has something in it, this is the only part of the page
  /// that wants an action, so it is the loudest thing on the page.
  Widget _queue(Palette p, MoneyStrings t, List<HeldSms> held, BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: p.accentWash,
        borderRadius: BorderRadius.circular(Radii.panel),
        border: Border.all(color: kAccent, width: 1.4),
      ),
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 13, 16, 11),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(t.autoQueueTitle(held.length),
                      style: MoneyText.base(p, size: 13, w: FontWeight.w700, color: p.accentText, height: 1.2, tracking: -0.01)),
                ),
              ],
            ),
          ),
          for (final HeldSms h in held) ...<Widget>[
            Divider(height: 1, color: p.accentLine),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 11, 16, 11),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: Text(h.body, maxLines: 2, overflow: TextOverflow.ellipsis,
                            style: MoneyText.base(p, size: 12.5, w: FontWeight.w500, color: p.ink, height: 1.3, tracking: 0)),
                      ),
                      const SizedBox(width: 10),
                      GestureDetector(
                        onTap: () => _teach(p, t, h),
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                          decoration: BoxDecoration(color: kAccent, borderRadius: BorderRadius.circular(Radii.control)),
                          child: Text(t.autoTeach,
                              style: MoneyText.base(p, size: 11.5, w: FontWeight.w700, color: Colors.white, height: 1.1, tracking: 0)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text('${h.sender} · ${_hm(h.at)} · ${t.teachWhy(h.reason)}',
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: MoneyText.base(p, size: 10.5, w: FontWeight.w500, color: p.ink3, height: 1.1, tracking: 0)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _teach(Palette p, MoneyStrings t, HeldSms h) async {
    final bool? saved = await showModalBottomSheet<bool>(
      useSafeArea: true,
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) => Directionality(
        textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
        child: _TeachSheet(store: widget.store, held: h, p: p, t: t),
      ),
    );
    if (saved == true) widget.store.showToast(t.autoTeachToast);
  }

  /// Empty, it says so quietly: nothing on this page wants him.
  Widget _quietQueue(Palette p, MoneyStrings t) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(Radii.panel),
        border: Border.all(color: p.ring),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.check_circle_outline_rounded, size: 17, color: p.ink3),
          const SizedBox(width: 9),
          Text(t.autoQueueEmpty, style: MoneyText.base(p, size: 12.5, w: FontWeight.w500, color: p.ink3, height: 1.2, tracking: 0)),
        ],
      ),
    );
  }

  /// Import is a deliberate act: it never runs by itself, so it is a row with
  /// its own button rather than a switch.
  Widget _import(Palette p, MoneyStrings t) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(Radii.panel),
        border: Border.all(color: p.ring),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.history_rounded, size: 19, color: p.ink2),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(t.autoImportTitle, style: MoneyText.base(p, size: 13.5, w: FontWeight.w600, height: 1.2, tracking: -0.01)),
                const SizedBox(height: 3),
                Text(t.autoImportSub,
                    style: MoneyText.base(p, size: 11, w: FontWeight.w500, color: p.ink3, height: 1.2, tracking: 0)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => _openImport(p, t),
            behavior: HitTestBehavior.opaque,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
              decoration: BoxDecoration(
                color: p.surface2,
                borderRadius: BorderRadius.circular(Radii.control),
                border: Border.all(color: p.ring),
              ),
              child: Text(t.autoImportAction,
                  style: MoneyText.base(p, size: 12, w: FontWeight.w700, color: p.ink2, height: 1.1, tracking: 0)),
            ),
          ),
        ],
      ),
    );
  }

  static String _hm(DateTime d, {String time = ''}) {
    if (time.isNotEmpty) return time;
    return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }
}

/// Importing old messages: the range first, then the senders, then the run.
///
/// The range is not decoration: it becomes the `since` the phone is asked for,
/// so what gets read, and therefore what can be written, is bounded by the
/// choice he made. The summary line carries both choices back to him before he
/// commits.
class _ImportSheet extends StatefulWidget {
  const _ImportSheet({required this.store, required this.p, required this.t, this.step = 0});
  final MoneyStore store;
  final Palette p;
  final MoneyStrings t;
  final int step;

  @override
  State<_ImportSheet> createState() => _ImportSheetState();
}

class _ImportSheetState extends State<_ImportSheet> {
  /// 0 is the range, 1 is the senders.
  late int _step = widget.step;
  int _range = 1;
  late final Set<String> _chosen = <String>{
    for (final SmsSource s in widget.store.sms.sources) s.sender,
    for (final HeldSms h in widget.store.sms.held) senderKey(h.sender),
  };
  bool _busy = false;
  String _note = '';

  /// The senders the phone actually holds messages from. This is the list he
  /// picks from, so it comes from the inbox, not from the accounts the app
  /// already knows.
  List<SmsSenderCount> _found = const <SmsSenderCount>[];
  bool _scanning = false;
  bool _scanRefused = false;

  static const List<int> _days = <int>[0, 7, 30, 90, 365];

  @override
  void initState() {
    super.initState();
    _scan();
  }

  Future<void> _scan() async {
    setState(() => _scanning = true);
    await SmsInbox.refreshPermission();
    final List<SmsSenderCount> found = SmsInbox.granted ? await SmsInbox.scanSenders() : const <SmsSenderCount>[];
    // Why the list is empty matters: a refused permission and an empty inbox
    // look the same from here unless we say which one it was.
    _scanRefused = !SmsInbox.granted;
    if (!mounted) return;
    setState(() {
      _found = found;
      _scanning = false;
      // Senders that already name an account of his start chosen, because that
      // is the link he is trying to make. The rest are there to pick.
      _chosen
        ..clear()
        ..addAll(<String>[
          for (final SmsSenderCount s in found)
            if (widget.store.data.matchAccount(s.address).account != null || looksLikeBankSender(s.address)) s.address,
        ]);
    });
  }

  /// A sender as he should see it: the account it names, or the sender itself,
  /// with how many messages it holds.
  String _senderLabel(SmsSenderCount s) {
    final Account? match = widget.store.data.matchAccount(s.address).account;
    final String who = match?.name ?? s.address;
    return '$who · ${s.count}';
  }

  DateTime? get _since {
    final int d = _days[_range];
    if (d == 0) return null;
    final DateTime now = DateTime.now();
    return DateTime(now.year, now.month, now.day).subtract(Duration(days: d - 1));
  }

  String _rangeLabel(MoneyStrings t) {
    switch (_range) {
      case 0:
        return t.importRangeAll;
      case 1:
        return t.importRangeWeek;
      case 2:
        return t.importRangeMonth;
      case 3:
        return t.importRangeQuarter;
      default:
        return t.importRangeYear;
    }
  }

  Future<void> _run() async {
    if (_chosen.isEmpty) {
      // An empty list is not his fault: say which reason it was, and where the
      // permission is if that is the one.
      setState(() => _note = _found.isEmpty
          ? (_scanRefused ? widget.t.importNothingRead : widget.t.smsNothingAtAll)
          : widget.t.importNoneChosen);
      return;
    }
    setState(() {
      _busy = true;
      _note = '';
    });
    await SmsInbox.refreshPermission();
    if (!SmsInbox.granted) {
      setState(() {
        _busy = false;
        _note = widget.t.importNothingRead;
      });
      return;
    }
    final List<SmsMessage> got = await SmsInbox.readNow(
      senders: _chosen.toList(),
      since: _since,
    );
    final SmsIngestReport rep = await widget.store.ingestSms(got);
    if (!mounted) return;
    widget.store.showToast(widget.t.smsReport(rep.written, rep.held));
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = widget.p;
    final MoneyStrings t = widget.t;
    final List<SmsSource> known = widget.store.sms.sources;
    final List<SmsSenderCount> found = _found;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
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
            Text(t.importTitle, style: MoneyText.base(p, size: 17, w: FontWeight.w700, height: 1.2, tracking: -0.01)),
            const SizedBox(height: 14),
            if (_step == 0) ...<Widget>[
              Text(t.importPeriod.toUpperCase(), style: MoneyText.label(p)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (int i = 0; i < _days.length; i++)
                    _chip(p, i == _range ? _label(i, t) : _label(i, t), i == _range, () => setState(() => _range = i)),
                ],
              ),
              const SizedBox(height: 18),
              _primary(p, t.importNext, () => setState(() => _step = 1)),
            ] else ...<Widget>[
              Text(t.importSenders.toUpperCase(), style: MoneyText.label(p)),
              const SizedBox(height: 10),
              if (found.isEmpty)
                Text(_scanning ? t.smsReading : (known.isEmpty ? t.smsNothingAtAll : t.autoAccountsEmpty),
                    style: MoneyText.base(p, size: 12, w: FontWeight.w500, color: p.ink3, height: 1.3, tracking: 0))
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    _chip(p, t.importAllSenders, _chosen.length == found.length, () {
                      setState(() {
                        if (_chosen.length == found.length) {
                          _chosen.clear();
                        } else {
                          _chosen
                            ..clear()
                            ..addAll(found.map((SmsSenderCount s) => s.address));
                        }
                      });
                    }),
                    for (final SmsSenderCount s in found)
                      _chip(p, _senderLabel(s), _chosen.contains(s.address), () {
                        setState(() {
                          if (!_chosen.remove(s.address)) _chosen.add(s.address);
                        });
                      }),
                  ],
                ),
              const SizedBox(height: 12),
              // What he is about to do, in his two choices.
              Text(t.importSummary(_rangeLabel(t), _chosen.length),
                  style: MoneyText.base(p, size: 11.5, w: FontWeight.w500, color: p.ink3, height: 1.3, tracking: 0)),
              if (_note.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                Text(_note, style: MoneyText.base(p, size: 11.5, w: FontWeight.w600, color: p.neg, height: 1.3, tracking: 0)),
              ],
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  Expanded(
                    child: GestureDetector(
                      onTap: _busy ? null : () => setState(() => _step = 0),
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        height: 46,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: p.surface2,
                          borderRadius: BorderRadius.circular(Radii.control),
                          border: Border.all(color: p.ring),
                        ),
                        child: Text(t.importPeriod,
                            style: MoneyText.base(p, size: 12.5, w: FontWeight.w600, color: p.ink2, height: 1.1, tracking: 0)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: _primary(p, t.importRun, _run),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _label(int i, MoneyStrings t) {
    switch (i) {
      case 0:
        return t.importRangeAll;
      case 1:
        return t.importRangeWeek;
      case 2:
        return t.importRangeMonth;
      case 3:
        return t.importRangeQuarter;
      default:
        return t.importRangeYear;
    }
  }

  Widget _chip(Palette p, String label, bool on, VoidCallback tap) {
    return GestureDetector(
      onTap: tap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: on ? p.accentWash : p.surface2,
          borderRadius: BorderRadius.circular(Radii.control),
          border: Border.all(color: on ? p.accentLine : p.ring),
        ),
        child: Text(label,
            style: MoneyText.base(p, size: 12, w: FontWeight.w600,
                color: on ? p.accentText : p.ink2, height: 1.1, tracking: 0)),
      ),
    );
  }

  Widget _primary(Palette p, String label, VoidCallback tap) {
    return GestureDetector(
      onTap: _busy ? null : tap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: kAccent, borderRadius: BorderRadius.circular(Radii.control)),
        child: Text(_busy ? '…' : label,
            style: MoneyText.base(p, size: 13, w: FontWeight.w700, color: Colors.white, height: 1.1, tracking: 0)),
      ),
    );
  }
}

/// The teach sheet: the message, what was missing, and the few fields he has
/// to fill for it to become an entry. The reader's own reading is prefilled
/// wherever it got that far, so he never retypes what the app already knows.
class _TeachSheet extends StatefulWidget {
  const _TeachSheet({required this.store, required this.held, required this.p, required this.t});
  final MoneyStore store;
  final HeldSms held;
  final Palette p;
  final MoneyStrings t;

  @override
  State<_TeachSheet> createState() => _TeachSheetState();
}

class _TeachSheetState extends State<_TeachSheet> {
  late final TextEditingController _amount = TextEditingController(
    text: widget.held.amount > 0 ? formatMoney(widget.held.amount) : '',
  );
  late final TextEditingController _merchant = TextEditingController(text: widget.held.merchant);
  late bool _outgoing = true;
  late String _accountId = _defaultAccount();
  String _error = '';

  String _defaultAccount() {
    final SmsSource? s = widget.store.sms.forSender(widget.held.sender);
    if (s != null && widget.store.data.accounts.any((Account a) => a.id == s.accountId)) return s.accountId;
    return widget.store.data.accounts.isEmpty ? '' : widget.store.data.accounts.first.id;
  }

  @override
  void dispose() {
    _amount.dispose();
    _merchant.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final String raw = _amount.text.replaceAll(RegExp(r'[^0-9.]'), '');
    final double? amount = double.tryParse(raw);
    if (amount == null || amount <= 0) {
      setState(() => _error = widget.t.teachAmountNeeded);
      return;
    }
    await widget.store.teachHeld(
      widget.held.id,
      amount: amount,
      outgoing: _outgoing,
      accountId: _accountId,
      merchant: _merchant.text,
      when: widget.held.at,
    );
    if (mounted) Navigator.of(context).pop(true);
  }

  Future<void> _skip() async {
    await widget.store.dismissHeld(widget.held.id);
    if (mounted) Navigator.of(context).pop(false);
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = widget.p;
    final MoneyStrings t = widget.t;
    final List<Account> accounts = widget.store.data.accounts;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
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
            Text(t.teachTitle, style: MoneyText.base(p, size: 17, w: FontWeight.w700, height: 1.2, tracking: -0.01)),
            const SizedBox(height: 10),
            // The message itself, so he is teaching this text and not a
            // summary of it.
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(color: p.surface2, borderRadius: BorderRadius.circular(Radii.control), border: Border.all(color: p.ring)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(widget.held.body, style: MoneyText.base(p, size: 12, w: FontWeight.w500, color: p.ink, height: 1.35, tracking: 0)),
                  const SizedBox(height: 5),
                  Text('${widget.held.sender} · ${t.teachWhy(widget.held.reason)}',
                      style: MoneyText.base(p, size: 10.5, w: FontWeight.w500, color: p.ink3, height: 1.1, tracking: 0)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(t.teachAmount.toUpperCase(), style: MoneyText.label(p)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(color: p.surface2, borderRadius: BorderRadius.circular(Radii.control), border: Border.all(color: _error.isEmpty ? p.ring : p.neg)),
              child: TextField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: MoneyText.base(p, size: 15, w: FontWeight.w600, height: 1.2, tracking: 0),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 13),
                  hintText: '0',
                  hintStyle: MoneyText.base(p, size: 15, w: FontWeight.w500, color: p.ink3, height: 1.2, tracking: 0),
                ),
              ),
            ),
            if (_error.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text(_error, style: MoneyText.base(p, size: 11, w: FontWeight.w600, color: p.neg, height: 1.2, tracking: 0)),
            ],
            const SizedBox(height: 14),
            Text(t.teachDirection.toUpperCase(), style: MoneyText.label(p)),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(child: _seg(p, t.teachOut, _outgoing, () => setState(() => _outgoing = true))),
                const SizedBox(width: 8),
                Expanded(child: _seg(p, t.teachIn, !_outgoing, () => setState(() => _outgoing = false))),
              ],
            ),
            const SizedBox(height: 14),
            Text(t.teachAccount.toUpperCase(), style: MoneyText.label(p)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final Account a in accounts)
                  GestureDetector(
                    onTap: () => setState(() => _accountId = a.id),
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: a.id == _accountId ? p.accentWash : p.surface2,
                        borderRadius: BorderRadius.circular(Radii.control),
                        border: Border.all(color: a.id == _accountId ? p.accentLine : p.ring),
                      ),
                      child: Text(a.name,
                          style: MoneyText.base(p, size: 12, w: FontWeight.w600,
                              color: a.id == _accountId ? p.accentText : p.ink2, height: 1.1, tracking: 0)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text(t.teachMerchant.toUpperCase(), style: MoneyText.label(p)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(color: p.surface2, borderRadius: BorderRadius.circular(Radii.control), border: Border.all(color: p.ring)),
              child: TextField(
                controller: _merchant,
                style: MoneyText.base(p, size: 14, w: FontWeight.w500, height: 1.2, tracking: 0),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 13),
                  hintText: widget.held.sender,
                  hintStyle: MoneyText.base(p, size: 14, w: FontWeight.w500, color: p.ink3, height: 1.2, tracking: 0),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: <Widget>[
                Expanded(
                  child: GestureDetector(
                    onTap: _skip,
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      height: 46,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: p.surface2,
                        borderRadius: BorderRadius.circular(Radii.control),
                        border: Border.all(color: p.ring),
                      ),
                      child: Text(t.teachSkip,
                          style: MoneyText.base(p, size: 13, w: FontWeight.w600, color: p.ink2, height: 1.1, tracking: 0)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GestureDetector(
                    onTap: _save,
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      height: 46,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: kAccent, borderRadius: BorderRadius.circular(Radii.control)),
                      child: Text(t.teachSave,
                          style: MoneyText.base(p, size: 13, w: FontWeight.w700, color: Colors.white, height: 1.1, tracking: 0)),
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

  Widget _seg(Palette p, String label, bool on, VoidCallback tap) {
    return GestureDetector(
      onTap: tap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? p.accentWash : p.surface2,
          borderRadius: BorderRadius.circular(Radii.control),
          border: Border.all(color: on ? p.accentLine : p.ring),
        ),
        child: Text(label,
            style: MoneyText.base(p, size: 13, w: FontWeight.w700,
                color: on ? p.accentText : p.ink2, height: 1.1, tracking: 0)),
      ),
    );
  }
}
