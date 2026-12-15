import 'package:flutter/material.dart';

import '../data/sms_inbox.dart';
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

/// One message the automation could not read, waiting to be taught.
class UnreadMessage {
  const UnreadMessage({required this.sender, required this.time, required this.body});
  final String sender;
  final String time;
  final String body;
}

/// One entry the automation wrote by itself. [sources] is how many messages
/// collapsed into it: a Telda notification and a BDC SMS for one purchase are
/// one entry with two sources, not two entries.
class AutoEntry {
  const AutoEntry({required this.merchant, required this.amount, required this.source, required this.time, this.sources = 1});
  final String merchant;
  final double amount;
  final String source;
  final String time;
  final int sources;
}

/// Review state until the device side exists. The real lists come from the
/// same bridge that writes the entries, so this page only draws them.
const List<AutoEntry> kAutoWritten = <AutoEntry>[
  AutoEntry(merchant: 'Carrefour', amount: 486.50, source: 'BDC SMS', time: '19:40', sources: 2),
  AutoEntry(merchant: 'Uber', amount: 75, source: 'CIB SMS', time: '20:44'),
  AutoEntry(merchant: 'Lamoakhza', amount: 320, source: 'Telda', time: '21:05'),
  AutoEntry(merchant: 'Vodafone', amount: 190, source: 'Vodafone Cash', time: '09:12'),
];

const List<UnreadMessage> kAutoQueue = <UnreadMessage>[
  UnreadMessage(sender: 'BDC', time: '18:02', body: 'تم خصم مبلغ 240.00 ج.م من حسابك المنتهي 4417'),
  UnreadMessage(sender: 'Telda', time: '12:31', body: 'Purchase at AMAZON EG for EGP 1,299.00'),
  UnreadMessage(sender: 'CIB', time: '08:15', body: 'حوالة واردة بمبلغ 3,500.00 ج.م'),
];

class _AutomationPage extends StatefulWidget {
  const _AutomationPage({required this.store});
  final MoneyStore store;

  @override
  State<_AutomationPage> createState() => _AutomationPageState();
}

class _AutomationPageState extends State<_AutomationPage> {
  /// Running is the state the page opens on: automation is on unless he stops
  /// it. It is a switch here, not a stored preference, until the device side
  /// owns it.
  bool _running = true;

  /// What the phone actually handed over on this open. Empty until the
  /// permission exists, and empty when it does not.
  List<SmsMessage> _messages = const <SmsMessage>[];
  bool _reading = false;

  @override
  void initState() {
    super.initState();
    _read();
  }

  Future<void> _read() async {
    setState(() => _reading = true);
    await SmsInbox.refreshPermission();
    final List<SmsMessage> got = SmsInbox.granted ? await SmsInbox.readNow() : const <SmsMessage>[];
    if (!mounted) return;
    setState(() {
      _messages = got;
      _reading = false;
    });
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
    // Real messages first: anything the parser could not read is what he has
    // to teach. The review list only appears when a capture asks for it.
    final List<UnreadMessage> queue = <UnreadMessage>[
      for (final SmsMessage m in _messages)
        if (!m.readable)
          UnreadMessage(
            sender: m.address,
            time: '${m.date.hour.toString().padLeft(2, '0')}:${m.date.minute.toString().padLeft(2, '0')}',
            body: m.body,
          ),
      if (reviewQueue) ...kAutoQueue,
    ];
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
        _status(p, t),
        const SizedBox(height: 10),
        _smsStatus(p, t),
        const SizedBox(height: 16),
        if (queue.isNotEmpty) ...<Widget>[
          _queue(p, t, queue),
          const SizedBox(height: 20),
        ] else ...<Widget>[
          _quietQueue(p, t),
          const SizedBox(height: 20),
        ],
        Text(t.autoWroteTitle.toUpperCase(), style: MoneyText.label(p)),
        const SizedBox(height: 10),
        _written(p, t),
        const SizedBox(height: 20),
        Text(t.autoImportTitle.toUpperCase(), style: MoneyText.label(p)),
        const SizedBox(height: 10),
        _import(p, t),
      ],
    );
  }

  /// First thing on the page: whether it is running, and the way to stop it.
  Widget _status(Palette p, MoneyStrings t) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      decoration: BoxDecoration(
        color: _running ? p.accentWash : p.surface,
        borderRadius: BorderRadius.circular(Radii.panel),
        border: Border.all(color: _running ? p.accentLine : p.ring, width: _running ? 1.4 : 1),
      ),
      child: Row(
        children: <Widget>[
          if (_running)
            PulseDot(color: kAccent)
          else
            Container(width: 9, height: 9, decoration: BoxDecoration(shape: BoxShape.circle, color: p.ink3)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(_running ? t.autoRunning : t.autoPaused,
                    style: MoneyText.base(p, size: 15.5, w: FontWeight.w700, height: 1.2, tracking: -0.02)),
                const SizedBox(height: 3),
                Text(_running ? t.autoRunningSub : t.autoPausedSub,
                    style: MoneyText.base(p, size: 11.5, w: FontWeight.w500, color: p.ink2, height: 1.2, tracking: 0)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => setState(() => _running = !_running),
            behavior: HitTestBehavior.opaque,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: _running ? p.surface2 : kAccent,
                borderRadius: BorderRadius.circular(Radii.control),
                border: Border.all(color: _running ? p.ring : kAccent),
              ),
              child: Text(_running ? t.autoStop : t.autoStart,
                  style: MoneyText.base(p, size: 12.5, w: FontWeight.w700, height: 1.1, tracking: 0, color: _running ? p.ink : Colors.white)),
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
    final bool ok = SmsInbox.granted;
    final DateTime? last = SmsInbox.lastCheck;
    final String when = last == null
        ? t.smsNever
        : '${last.hour.toString().padLeft(2, '0')}:${last.minute.toString().padLeft(2, '0')}';
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
      decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(Radii.panel), border: Border.all(color: p.ring)),
      child: Row(
        children: <Widget>[
          Icon(ok ? Icons.sms_rounded : Icons.sms_failed_rounded, size: 18, color: ok ? p.ink2 : p.ink3),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(ok ? t.smsGranted : t.smsDenied,
                    style: MoneyText.base(p, size: 12.5, w: FontWeight.w600, height: 1.2, tracking: -0.01)),
                const SizedBox(height: 3),
                Text(
                  ok
                      ? (_reading
                          ? t.smsReading
                          : '${t.smsLastCheck(when)} · ${t.smsCount(SmsInbox.readCount)}')
                      : t.smsDeniedBody,
                  style: MoneyText.base(p, size: 10.5, w: FontWeight.w500, color: p.ink3, height: 1.25, tracking: 0),
                ),
              ],
            ),
          ),
          if (!ok) ...<Widget>[
            const SizedBox(width: 8),
            GestureDetector(
              onTap: _allow,
              behavior: HitTestBehavior.opaque,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(color: kAccent, borderRadius: BorderRadius.circular(Radii.control)),
                child: Text(t.smsEnable,
                    style: MoneyText.base(p, size: 11.5, w: FontWeight.w700, color: Colors.white, height: 1.1, tracking: 0)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// When the queue has something in it, this is the only part of the page
  /// that wants an action, so it is the loudest thing on the page.
  Widget _queue(Palette p, MoneyStrings t, List<UnreadMessage> queue) {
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
                  child: Text(t.autoQueueTitle(queue.length),
                      style: MoneyText.base(p, size: 13, w: FontWeight.w700, color: p.accentText, height: 1.2, tracking: -0.01)),
                ),
              ],
            ),
          ),
          for (int i = 0; i < queue.length; i++) ...<Widget>[
            Divider(height: 1, color: p.accentLine),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 11, 16, 11),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(queue[i].body, maxLines: 2, overflow: TextOverflow.ellipsis,
                            style: MoneyText.base(p, size: 12.5, w: FontWeight.w500, color: p.ink, height: 1.3, tracking: 0)),
                        const SizedBox(height: 4),
                        Text('${queue[i].sender} · ${queue[i].time}',
                            style: MoneyText.base(p, size: 10.5, w: FontWeight.w500, color: p.ink3, height: 1.1, tracking: 0)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  GestureDetector(
                    onTap: () => widget.store.showToast(t.autoTeachToast),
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
            ),
          ],
        ],
      ),
    );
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

  Widget _written(Palette p, MoneyStrings t) {
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(Radii.panel),
        border: Border.all(color: p.ring),
      ),
      child: Column(
        children: <Widget>[
          for (int i = 0; i < kAutoWritten.length; i++) ...<Widget>[
            if (i > 0) Divider(height: 1, color: p.ring),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: p.surface2, shape: BoxShape.circle, border: Border.all(color: p.ring)),
                    child: Icon(Icons.bolt_rounded, size: 15, color: p.ink2),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(kAutoWritten[i].merchant,
                            style: MoneyText.base(p, size: 13.5, w: FontWeight.w600, height: 1.2, tracking: -0.01)),
                        const SizedBox(height: 3),
                        Row(
                          children: <Widget>[
                            Flexible(
                              child: Text('${kAutoWritten[i].source} · ${kAutoWritten[i].time}', maxLines: 1, overflow: TextOverflow.ellipsis,
                                  style: MoneyText.base(p, size: 10.5, w: FontWeight.w500, color: p.ink3, height: 1.1, tracking: 0)),
                            ),
                            if (kAutoWritten[i].sources > 1) ...<Widget>[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(color: p.accentWash, borderRadius: BorderRadius.circular(6)),
                                child: Text(t.autoSources(kAutoWritten[i].sources),
                                    style: MoneyText.base(p, size: 9.5, w: FontWeight.w700, color: p.accentText, height: 1.1, tracking: 0)),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(formatMoney(kAutoWritten[i].amount),
                        style: MoneyText.base(p, size: 13, w: FontWeight.w700, height: 1.1, tracking: -0.01)),
                  ),
                ],
              ),
            ),
          ],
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
            onTap: () => widget.store.showToast(t.autoImportToast),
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
}
