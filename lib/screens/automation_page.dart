import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../data/automation.dart';
import '../data/banks.dart';
import '../data/models.dart';
import '../data/sms_inbox.dart';
import '../data/sms_ledger.dart';
import '../data/sms_parse.dart';
import '../data/store.dart';
import '../design/account_state.dart';
import '../design/refusal.dart';
import '../data/format.dart';
import '../design/motion.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';
import '../review.dart';

Future<void> showAutomationPage(
  BuildContext context, {
  required MoneyStore store,
}) {
  return Navigator.of(context).push(
    appPageRoute<void>(
      Directionality(
        textDirection: MoneyStrings(store.uiLang).ar
            ? TextDirection.rtl
            : TextDirection.ltr,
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

class _AutomationPageState extends State<_AutomationPage>
    with WidgetsBindingObserver {
  /// Running is the state the page opens on: automation is on unless he stops
  /// it. It is a switch here, not a stored preference, until the device side
  /// owns it.
  bool _running = true;

  /// The name of a bank that is not on the short list, typed by him.
  final TextEditingController _bankName = TextEditingController();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _bankName.dispose();
    super.dispose();
  }

  /// He grants the exemption in the system's own dialog and comes back. The
  /// state is asked again on every return to the front, and the card redraws
  /// with that answer: a warning that outlives the grant is the reason he was
  /// asked for the same permission three times.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    SmsInbox.refreshBatteryState().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The state is the phone's, and it changes while the app is away: he
    // allows the exemption in the system dialog, comes back, and the card must
    // already know. Asked here and on every return to the front.
    SmsInbox.refreshBatteryState().then((_) {
      if (mounted) setState(() {});
    });
    // Every way data can arrive - a restore, a payload, an older build's blob -
    // has to end with the banks his accounts imply. Seeding is idempotent, so
    // running it here costs nothing and covers any path that forgot.
    widget.store.seedAutoBanks();
    // The rules live on the profile's row. A refusal there is the answer to
    // opening this page, so it arrives as a popup with the database's words,
    // not as a toast cut off at the edge of the screen.
    widget.store.saveAuto().then((_) {
      if (!mounted) return;
      final String why = widget.store.profileError;
      if (why.isEmpty) return;
      final MoneyStrings t = MoneyStrings(widget.store.uiLang);
      showRefusal(
        context,
        p: widget.store.lightTheme ? Palette.light : Palette.dark,
        t: t,
        reason: why,
      );
    });
    // The senders the phone holds messages from, so a bank our catalog has
    // never heard of is offered here instead of being read and dropped. It is
    // a list of who wrote, not a read of what they said: nothing is written.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (reviewSenders) {
        // Review hook: a list the shape of his phone's, so the collapsed row
        // and the picker can be looked at in a capture. Never fires in an
        // installed build, which has no query string.
        setState(() {
          _found = <SmsSenderCount>[
            const SmsSenderCount('KinoEeG', 5, money: 4),
            const SmsSenderCount('Nawy Share', 12, money: 9),
            const SmsSenderCount('EAGLE', 8, money: 6),
            const SmsSenderCount('TOWN TEAM', 6, money: 5),
            const SmsSenderCount('VF-Cash', 51, money: 34),
            const SmsSenderCount('WUZUZ', 1, money: 1),
            const SmsSenderCount('Halan', 1, money: 1),
            const SmsSenderCount('6699', 6),
            const SmsSenderCount('Microsoft', 6),
            const SmsSenderCount('Amazon', 4),
            const SmsSenderCount('TikTok', 4),
            const SmsSenderCount('Bosta', 1),
            const SmsSenderCount('inDrive', 1),
            const SmsSenderCount('Brevo', 1),
            const SmsSenderCount('+201000000000', 3),
          ];
        });
        if (reviewSendersOpen == 'open') {
          // A beat after the page is on screen: the sheet needs a route that
          // is current, and on the very first frame it is not.
          Timer(const Duration(milliseconds: 700), () {
            if (!mounted) return;
            _openSenderPicker(
              MoneyScope.of(context).palette,
              MoneyStrings(widget.store.uiLang),
              _unclaimed,
            );
          });
        }
        return;
      }
      _discoverSenders();
    });
    // Opening this screen reads nothing. His phone's messages are read when he
    // presses Import, and only then: a page that reads on open shows him
    // messages he did not ask for and marks them imported before he has seen
    // one.
    // Review hook. It cannot fire on a phone: an installed build has no query
    // string, so reviewLinkHeld is false there, exactly like every other hook
    // in this app. (An assert wrapper would be stripped from a release build
    // and the hook would stop working in the build it is meant to review.)
    if (reviewLinkHeld) {
      // The simulated messages are ingested just after the first frame, so
      // wait for one to be waiting instead of racing it.
      int tries = 0;
      Timer.periodic(const Duration(milliseconds: 400), (Timer timer) {
        tries++;
        final bool ready =
            widget.store.sms.held.isNotEmpty &&
            widget.store.data.accounts.isNotEmpty;
        if (!mounted || ready || tries > 40) {
          timer.cancel();
          if (!mounted || !ready) return;
          final Palette p = widget.store.lightTheme
              ? Palette.light
              : Palette.dark;
          _linkAndAdd(
            p,
            MoneyStrings(widget.store.uiLang),
            widget.store.sms.held.first,
          );
          // Review hook: `import=after` opens the import section once the link
          // above has given a bank its sender, so the candidate list has rows.
          if (reviewImport == 'after') {
            Future<void>.delayed(const Duration(seconds: 2), () {
              if (!mounted) return;
              _openImport(
                p,
                MoneyStrings(widget.store.uiLang),
                step: 2,
                demo: true,
              );
            });
          }
        }
      });
    }
    if (reviewIgnoreHeld) {
      int tries = 0;
      Timer.periodic(const Duration(milliseconds: 400), (Timer timer) {
        tries++;
        final bool ready = widget.store.sms.held.isNotEmpty;
        if (!mounted || ready || tries > 40) {
          timer.cancel();
          if (!mounted || !ready) return;
          // The same call the Ignore button makes, so what the list does after
          // it is the list's own behaviour, not a hook's.
          widget.store.ignoreSender(widget.store.sms.held.first.sender).then((
            int dropped,
          ) {
            if (!mounted) return;
            setState(() {});
            widget.store.showToast(
              MoneyStrings(widget.store.uiLang).autoIgnored(dropped),
            );
          });
        }
      });
    }
    if (reviewImport.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final Palette p = widget.store.lightTheme
            ? Palette.light
            : Palette.dark;
        _openImport(
          p,
          MoneyStrings(widget.store.uiLang),
          step: reviewImport == 'senders' ? 1 : 0,
          demo: reviewImport == 'candidates' || reviewImport == 'senders',
        );
      });
    }
  }

  /// Whether the import section is open on the page, and the step it opens at.
  bool _importOpen = false;
  int _importStep = 0;
  bool _importDemo = false;

  /// Asks for the permission and says what came back. A button that changes
  /// nothing and says nothing is a button that looks broken.
  Future<void> _allow() async {
    final MoneyStrings t = MoneyStrings(widget.store.uiLang);
    final bool ok = await SmsInbox.ask();
    if (!mounted) return;
    setState(() => _refused = !ok);
    // Reading is armed the moment he allows it, so the switch is not the only
    // thing standing between him and a reader that works.
    if (ok) {
      await widget.store.resumeReader();
      await _discoverSenders();
    }
    widget.store.showToast(
      ok ? t.autoAllowedNow : (kIsWeb ? t.autoWebNoReading : t.autoNotAllowed),
    );
  }

  /// True once he has refused the permission on this screen. Android shows the
  /// prompt once and then never again, so the same button cannot be offered a
  /// second time: it becomes the route to the system settings, which is the
  /// only place left that can turn it on.
  bool _refused = false;

  /// The button under the permission card: ask the first time, open the
  /// settings after a refusal.
  Future<void> _permissionAction() async {
    if (_refused) {
      await SmsInbox.openSystemSettings();
      return;
    }
    await _allow();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.store,
      builder: (BuildContext ctx, Widget? _) {
        final Palette p = widget.store.lightTheme
            ? Palette.light
            : Palette.dark;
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
    // The banks and their rules live on the account's row, so the page is a
    // shape until that read answers.
    if (accountPending(widget.store)) {
      return SingleChildScrollView(
        padding: EdgeInsets.only(
          top: MediaQuery.of(context).padding.top + 10,
          bottom: 28 + bottomInset(context),
        ),
        child: AccountPending(
          store: widget.store,
          p: p,
          t: t,
          kind: SkeletonKind.automation,
        ),
      );
    }
    final List<HeldSms> held = widget.store.sms.held;
    return ListView(
      padding: EdgeInsets.fromLTRB(
        Space.page,
        MediaQuery.of(context).padding.top + 10,
        Space.page,
        28 + bottomInset(context),
      ),
      children: staggerList(<Widget>[
        Row(
          children: <Widget>[
            Semantics(
              button: true,
              label: t.backLabel,
              child: GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: p.surface2,
                    shape: BoxShape.circle,
                    border: Border.all(color: p.ring),
                  ),
                  child: Icon(
                    Icons.arrow_back_rounded,
                    size: 18,
                    color: p.ink2,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                t.autoTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: MoneyText.base(
                  p,
                  size: 16,
                  w: FontWeight.w700,
                  height: 1.2,
                  tracking: -0.01,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        // One card about permission, not two: without it there is no state to
        // report and nothing to switch, so the permission line and its button
        // are the whole card.
        if (!SmsInbox.granted) ...<Widget>[_permission(p, t)] else ...<Widget>[
          _status(p, t),
          const SizedBox(height: 10),
          _smsStatus(p, t),
        ],
        const SizedBox(height: 18),
        // The linkage: which accounts it reads from, and which sender feeds
        // each one. This is the same model the Accounts list draws, seen from
        // the reading side. It is not a log of what was written.
        Text(t.autoBanksLabel.toUpperCase(), style: MoneyText.label(p)),
        const SizedBox(height: 10),
        if (_unclaimed.isNotEmpty) _suggestions(p, t),
        _banks(p, t),
        const SizedBox(height: 14),
        _addBank(p, t),
        const SizedBox(height: 20),
        // The queue has its own heading: without it, "Nothing waiting" sat
        // directly above a list of five ready messages and read as the app
        // saying nothing at all had been read.
        Text(t.autoQueueLabel.toUpperCase(), style: MoneyText.label(p)),
        const SizedBox(height: 10),
        if (held.isNotEmpty) ...<Widget>[
          _queue(p, t, held, context),
          const SizedBox(height: 20),
        ] else ...<Widget>[_quietQueue(p, t), const SizedBox(height: 20)],
        // Rows a message wrote with no confirmed account. They are already in
        // his ledger and no balance moved for them; this is where he says
        // where they belong. Nothing here files them by itself.
        if (widget.store.smsNeedsReview.isNotEmpty) ...<Widget>[
          _reviewRows(p, t, context),
          const SizedBox(height: 20),
        ],
        Text(t.autoImportTitle.toUpperCase(), style: MoneyText.label(p)),
        const SizedBox(height: 10),
        _import(p, t),
      ]),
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
        border: Border.all(
          color: running ? p.accentLine : p.ring,
          width: running ? 1.4 : 1,
        ),
      ),
      child: Row(
        children: <Widget>[
          if (running)
            PulseDot(color: kAccent)
          else
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(shape: BoxShape.circle, color: p.ink3),
            ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  !allowed
                      ? t.autoNeedsPermission
                      : (running ? t.autoRunning : t.autoPaused),
                  style: MoneyText.base(
                    p,
                    size: 15.5,
                    w: FontWeight.w700,
                    height: 1.2,
                    tracking: -0.02,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  !allowed
                      ? t.autoNeedsPermissionSub
                      : (running ? t.autoRunningSub : t.autoPausedSub),
                  style: MoneyText.base(
                    p,
                    size: 11.5,
                    w: FontWeight.w500,
                    color: p.ink2,
                    height: 1.2,
                    tracking: 0,
                  ),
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: running ? p.surface2 : kAccent,
                  borderRadius: BorderRadius.circular(Radii.control),
                  border: Border.all(color: running ? p.ring : kAccent),
                ),
                child: Text(
                  running ? t.autoStop : t.autoStart,
                  style: MoneyText.base(
                    p,
                    size: 12.5,
                    w: FontWeight.w700,
                    height: 1.1,
                    tracking: 0,
                    color: running ? p.ink : Colors.white,
                  ),
                ),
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
  /// One card per bank, the shape the web automation page uses: what it reads,
  /// where its money goes, the senders it accepts, and the way to take it off.
  /// The senders this phone has messages from. Read when the page opens, so
  /// the suggestions are there before he presses anything, and again after a
  /// permission is granted.
  List<SmsSenderCount> _found = const <SmsSenderCount>[];

  Future<void> _discoverSenders() async {
    // The permission is the phone's answer, asked now rather than remembered:
    // a cold start that trusted a memory said "needs permission" for a
    // permission that was granted.
    await SmsInbox.refreshPermission();
    if (!mounted) return;
    setState(() {});
    if (!SmsInbox.granted) return;
    final List<SmsSenderCount> found = await SmsInbox.scanSenders();
    if (!mounted) return;
    setState(() => _found = found);
  }

  /// The senders the phone holds messages from that no bank on this page
  /// claims. They are the banks the catalog does not know about, and they used
  /// to be read and then dropped in silence.
  List<SmsSenderCount> get _unclaimed {
    final Set<String> claimed = <String>{};
    for (final AutoBank b in widget.store.auto.banks) {
      for (final String s in b.senders) {
        claimed.add(senderKey(s));
      }
    }
    for (final SmsSource s in widget.store.sms.sources) {
      claimed.add(senderKey(s.sender));
    }
    return <SmsSenderCount>[
      for (final SmsSenderCount f in _found)
        if (!claimed.contains(senderKey(f.address))) f,
    ];
  }

  /// The senders this phone holds messages from, as one line.
  ///
  /// It used to be a row per sender, which on his phone was a screen and a half
  /// of shops, couriers and phone numbers above the bank list. He asked for the
  /// opposite: one row that says how many there are, closed by default, and a
  /// picker that opens when he wants it. Nothing is created from here until he
  /// has chosen.
  Widget _suggestions(Palette p, MoneyStrings t) {
    final List<SmsSenderCount> found = _unclaimed;
    if (found.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GestureDetector(
        onTap: () => _openSenderPicker(p, t, found),
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 13, 10, 13),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(Radii.panel),
            border: Border.all(color: p.ring),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  t.autoSendersRow(found.length),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MoneyText.base(
                    p,
                    size: 13,
                    w: FontWeight.w600,
                    height: 1.25,
                    tracking: 0,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right_rounded, size: 20, color: p.ink3),
            ],
          ),
        ),
      ),
    );
  }

  /// The picker: the senders that look like money first, everything else
  /// below, and a tick per sender. Nothing is linked until he presses the
  /// button, and a sender he does not tick is not touched.
  Future<void> _openSenderPicker(
    Palette p,
    MoneyStrings t,
    List<SmsSenderCount> found,
  ) async {
    final List<SmsSenderCount> banks = <SmsSenderCount>[
      for (final SmsSenderCount f in found)
        if (f.looksLikeMoney) f,
    ]..sort((SmsSenderCount a, SmsSenderCount b) => b.money.compareTo(a.money));
    final List<SmsSenderCount> rest = <SmsSenderCount>[
      for (final SmsSenderCount f in found)
        if (!f.looksLikeMoney) f,
    ];
    final Set<String> picked = <String>{};
    // The palette is read here, above the sheet: the sheet is built in the
    // navigator's overlay, where this screen's scope is not an ancestor, and
    // asking for it there threw instead of drawing.
    final Palette sheetPalette = p;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      // A sheet is a sheet on a desk too: it keeps a reading width and
      // sits in the middle of the window instead of running edge to edge.
      constraints: const BoxConstraints(maxWidth: 560),
      backgroundColor: Colors.transparent,
      sheetAnimationStyle: kSheetStyle,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setSheet) {
          final MoneyStrings st = MoneyStrings(widget.store.uiLang);
          final Palette sp = sheetPalette;
          Widget row(SmsSenderCount f) {
            final bool on = picked.contains(f.address);
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setSheet(() {
                if (on) {
                  picked.remove(f.address);
                } else {
                  picked.add(f.address);
                }
              }),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 11),
                child: Row(
                  children: <Widget>[
                    Icon(
                      on
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: 20,
                      color: on ? kAccent : sp.ink3,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        st.autoSuggested(f.count, f.address),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: MoneyText.base(
                          sp,
                          size: 13,
                          w: FontWeight.w600,
                          height: 1.3,
                          tracking: 0,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.78,
            ),
            decoration: BoxDecoration(
              color: sp.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(Radii.panel),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 4),
                    child: Text(
                      st.autoSendersPickTitle,
                      style: MoneyText.base(
                        sp,
                        size: 16,
                        w: FontWeight.w700,
                        height: 1.25,
                        tracking: 0,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 6),
                    child: Text(
                      st.autoSendersPickBody,
                      style: MoneyText.base(
                        sp,
                        size: 12,
                        color: sp.ink2,
                        height: 1.4,
                        tracking: 0,
                      ),
                    ),
                  ),
                  Flexible(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(18, 6, 18, 8),
                      children: <Widget>[
                        if (banks.isNotEmpty) ...<Widget>[
                          Text(
                            st.autoSendersSuggested.toUpperCase(),
                            style: MoneyText.label(sp),
                          ),
                          for (final SmsSenderCount f in banks) row(f),
                        ],
                        if (rest.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 10),
                          Text(
                            st.autoSendersOthers.toUpperCase(),
                            style: MoneyText.label(sp),
                          ),
                          for (final SmsSenderCount f in rest) row(f),
                        ],
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 14),
                    child: GestureDetector(
                      onTap: picked.isEmpty
                          ? null
                          : () async {
                              final List<String> chosen = picked.toList();
                              Navigator.of(ctx).pop();
                              for (final String address in chosen) {
                                await widget.store.addBankForSender(address);
                              }
                              if (mounted) setState(() {});
                            },
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        height: 50,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: picked.isEmpty ? sp.surface2 : kAccent,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          st.autoSendersAdd(picked.length),
                          style: MoneyText.base(
                            sp,
                            size: 14,
                            w: FontWeight.w700,
                            color: picked.isEmpty ? sp.ink3 : Colors.white,
                            height: 1.2,
                            tracking: 0,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _banks(Palette p, MoneyStrings t) {
    final List<AutoBank> banks = widget.store.auto.banks;
    if (banks.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(Radii.panel),
          border: Border.all(color: p.ring),
        ),
        child: Text(
          t.autoNoBanks,
          style: MoneyText.base(
            p,
            size: 12.5,
            w: FontWeight.w500,
            color: p.ink3,
            height: 1.35,
            tracking: 0,
          ),
        ),
      );
    }
    final List<Widget> cards = <Widget>[];
    for (final AutoBank b in banks) {
      final int at = widget.store.data.accounts.indexWhere(
        (Account a) => a.id == b.accountId,
      );
      final Account? linked = at >= 0 ? widget.store.data.accounts[at] : null;
      final String meta = linked != null
          ? '${t.autoInto} ${linked.name}'
          : (b.accountId.isEmpty ? t.autoNoAccountForBank : t.autoAccountGone);
      cards.add(
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(Radii.panel),
            border: Border.all(color: p.ring),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: p.surface2,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: p.ring),
                    ),
                    child: Text(
                      b.name(t.ar).substring(0, 1).toUpperCase(),
                      style: MoneyText.base(
                        p,
                        size: 14,
                        w: FontWeight.w700,
                        color: p.ink2,
                        height: 1.1,
                        tracking: 0,
                      ),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          b.name(t.ar),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: MoneyText.base(
                            p,
                            size: 13.5,
                            w: FontWeight.w600,
                            height: 1.2,
                            tracking: -0.01,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          meta,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: MoneyText.base(
                            p,
                            size: 10.5,
                            w: FontWeight.w500,
                            color: linked != null ? p.ink3 : p.warn,
                            height: 1.15,
                            tracking: 0,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // One switch per source, each beside the sentence that says what it
              // reads. A source with nothing to read says so instead of offering
              // a switch that would do nothing.
              // One line, label first, switch at the trailing edge: a switch that
              // sits on its own line reads as belonging to the row below it.
              // The switch can only be on while the permission is actually
              // held. A bank saved earlier with the switch on, on a phone that
              // never granted it, reads off here rather than claiming to read.
              _switchRow(p, t.autoReadsSms, b.sms && SmsInbox.granted, () {
                if (!SmsInbox.granted) {
                  widget.store.showToast(t.autoNeedsPermissionFirst);
                  return;
                }
                widget.store.setAutoSource(b.id, sms: !b.sms);
              }),
              if (!SmsInbox.granted)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    t.autoSwitchWaitsPermission,
                    style: MoneyText.base(
                      p,
                      size: 11,
                      w: FontWeight.w500,
                      color: p.ink3,
                      height: 1.2,
                      tracking: 0,
                    ),
                  ),
                ),
              // One source, and only the one that works: bank app notifications
              // are not read in this build, so there is no second switch and no
              // line about a bank app being missing. A control that cannot do
              // anything is worse than no control.
              const SizedBox(height: 10),
              if (b.senders.isEmpty)
                Text(
                  t.autoNoSenders,
                  style: MoneyText.base(
                    p,
                    size: 11,
                    w: FontWeight.w500,
                    color: p.ink3,
                    height: 1.2,
                    tracking: 0,
                  ),
                )
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    for (final String sender in b.senders)
                      GestureDetector(
                        onTap: () async {
                          await widget.store.removeAutoSender(b.id, sender);
                          if (mounted) setState(() {});
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: p.surface2,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: p.ring),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                sender,
                                textDirection: TextDirection.ltr,
                                style: MoneyText.base(
                                  p,
                                  size: 10.5,
                                  w: FontWeight.w600,
                                  color: p.ink2,
                                  height: 1.1,
                                  tracking: 0,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Icon(
                                Icons.close_rounded,
                                size: 11,
                                color: p.ink3,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              if (b.rules.isNotEmpty) ...<Widget>[
                const SizedBox(height: 10),
                Text(t.autoRulesTaught, style: MoneyText.label(p)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    for (final AutoRule r in b.rules)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: p.surface2,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: p.ring),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              r.dir < 0
                                  ? Icons.arrow_upward_rounded
                                  : Icons.arrow_downward_rounded,
                              size: 11,
                              color: p.ink3,
                            ),
                            const SizedBox(width: 4),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 190),
                              child: Text(
                                r.label(t.ar),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: MoneyText.base(
                                  p,
                                  size: 10.5,
                                  w: FontWeight.w600,
                                  color: p.ink2,
                                  height: 1.1,
                                  tracking: 0,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
              if (linked == null && b.sms) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  widget.store.data.accounts.isEmpty
                      ? t.autoLinkNoAccount
                      : t.autoNoAccountWarn,
                  style: MoneyText.base(
                    p,
                    size: 11,
                    w: FontWeight.w600,
                    color: p.warn,
                    height: 1.25,
                    tracking: 0,
                  ),
                ),
              ],
              if (widget.store.data.accounts.isNotEmpty) ...<Widget>[
                const SizedBox(height: 10),
                // Where its money goes, changed in place. The label is what keeps
                // these chips from reading as senders.
                Text(t.autoGoesInto, style: MoneyText.label(p)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    for (final Account a in widget.store.data.accounts)
                      GestureDetector(
                        onTap: () async {
                          await widget.store.setAutoAccount(b.id, a.id);
                          if (mounted) setState(() {});
                        },
                        // An account that is not this bank's account reads as a
                        // choice, not as an assignment: a plus and a muted outline
                        // say "tap to link this one", where a plain grey chip next
                        // to "Goes into" read as if it were already true.
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: a.id == b.accountId
                                ? p.accentWash
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(
                              color: a.id == b.accountId ? kAccent : p.ring,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              // An empty radio circle, not a plus: a "+" here would
                              // read as "add an account", the same mark the Add a bank
                              // buttons on this page use. This chip is a selection.
                              Icon(
                                a.id == b.accountId
                                    ? Icons.check_rounded
                                    : Icons.radio_button_unchecked,
                                size: 13,
                                color: a.id == b.accountId
                                    ? p.accentText
                                    : p.ink3,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                a.name,
                                style: MoneyText.base(
                                  p,
                                  size: 10.5,
                                  w: a.id == b.accountId
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  color: a.id == b.accountId
                                      ? p.accentText
                                      : p.ink3,
                                  height: 1.1,
                                  tracking: 0,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 6),
              GestureDetector(
                onTap: () async {
                  await widget.store.removeAutoBank(b.id);
                  if (mounted) setState(() {});
                },
                behavior: HitTestBehavior.opaque,
                child: Container(
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: p.ring),
                  ),
                  child: Text(
                    t.autoRemoveBank,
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
      );
    }
    return Column(children: cards);
  }

  /// Add a bank from the catalog, or one he types himself with its sender.
  Widget _addBank(Palette p, MoneyStrings t) {
    final Set<String> have = <String>{
      for (final AutoBank b in widget.store.auto.banks) b.id,
    };
    final List<Bank> rest = kBanks
        .where((Bank b) => !have.contains(b.id))
        .toList();
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(Radii.panel),
        border: Border.all(color: p.ring),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            t.autoAddBank,
            style: MoneyText.base(
              p,
              size: 12.5,
              w: FontWeight.w700,
              color: p.ink,
              height: 1.2,
              tracking: 0,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final Bank b in rest.take(8))
                GestureDetector(
                  onTap: () async {
                    await widget.store.addAutoBank(
                      id: b.id,
                      en: b.en,
                      ar: b.ar,
                    );
                    if (mounted) setState(() {});
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: p.surface2,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: p.ring),
                    ),
                    child: Text(
                      '+ ${b.name(t.ar)}',
                      style: MoneyText.base(
                        p,
                        size: 10.5,
                        w: FontWeight.w600,
                        color: p.ink2,
                        height: 1.1,
                        tracking: 0,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          // The list above is a shortcut, not the limit: any bank he deals with
          // can be added by typing its name.
          Row(
            children: <Widget>[
              Expanded(
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: p.surface2,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: p.ring),
                  ),
                  child: TextField(
                    controller: _bankName,
                    style: MoneyText.base(
                      p,
                      size: 12.5,
                      w: FontWeight.w500,
                      color: p.ink,
                      height: 1.2,
                      tracking: 0,
                    ),
                    cursorColor: kAccent,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _addTypedBank(t),
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText: t.bankAnyName,
                      hintStyle: MoneyText.base(
                        p,
                        size: 12.5,
                        w: FontWeight.w500,
                        color: p.ink3,
                        height: 1.2,
                        tracking: 0,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => _addTypedBank(t),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: p.surface2,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: p.ring),
                  ),
                  child: Text(
                    t.bankAdd,
                    style: MoneyText.base(
                      p,
                      size: 12,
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
      ),
    );
  }

  /// A bank that is not on the short list: its name becomes its identity, and
  /// the sender keys and the account link are set on its card like any other.
  Future<void> _addTypedBank(MoneyStrings t) async {
    final String name = _bankName.text.trim();
    if (name.isEmpty) return;
    final String id =
        'own-${name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-')}';
    if (widget.store.auto.banks.any((AutoBank b) => b.id == id)) {
      widget.store.showToast(t.bankAlreadyThere);
      return;
    }
    await widget.store.addAutoBank(id: id, en: name, ar: name);
    _bankName.clear();
    if (!mounted) return;
    widget.store.showToast(t.bankAdded(name));
    setState(() {});
  }

  /// A choice in the link sheet: on or off, and it says which.
  Widget _pickChip(Palette p, String label, bool on, VoidCallback tap) {
    return GestureDetector(
      onTap: tap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: on ? p.accentWash : p.surface2,
          borderRadius: BorderRadius.circular(Radii.control),
          border: Border.all(color: on ? kAccent : p.ring, width: on ? 1.4 : 1),
        ),
        child: Text(
          label,
          style: MoneyText.base(
            p,
            size: 12,
            w: FontWeight.w600,
            color: on ? p.accentText : p.ink2,
            height: 1.1,
            tracking: 0,
          ),
        ),
      ),
    );
  }

  Widget _bigButton(Palette p, String label, VoidCallback tap) {
    return GestureDetector(
      onTap: tap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: kAccent,
          borderRadius: BorderRadius.circular(Radii.control),
        ),
        child: Text(
          label,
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
    );
  }

  /// A labelled switch on one line: the label takes the space it needs, the
  /// switch keeps its own 44x26 at the trailing edge, and the whole line is one
  /// 44-high target. Used for every switch on this page so none of them can
  /// drift onto the line below its label, in either language.
  Widget _switchRow(Palette p, String label, bool on, VoidCallback tap) {
    return GestureDetector(
      onTap: tap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        height: 44,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Expanded(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: MoneyText.base(
                  p,
                  size: 11.5,
                  w: FontWeight.w500,
                  color: p.ink2,
                  height: 1.25,
                  tracking: 0,
                ),
              ),
            ),
            const SizedBox(width: 10),
            _switch(p, on, tap),
          ],
        ),
      ),
    );
  }

  Widget _switch(Palette p, bool on, VoidCallback tap) {
    return GestureDetector(
      onTap: tap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: 44,
        height: 26,
        padding: const EdgeInsets.all(3),
        alignment: on ? Alignment.centerRight : Alignment.centerLeft,
        decoration: BoxDecoration(
          color: on ? kAccent : p.surface2,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: on ? kAccent : p.ring),
        ),
        child: Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: on ? Colors.white : p.ink3,
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }

  /// Import opens in place, under its own section, rather than in a sheet over
  /// the page: he can see the page it is about while he chooses.
  void _openImport(
    Palette p,
    MoneyStrings t, {
    int step = 0,
    bool demo = false,
  }) {
    setState(() {
      _importOpen = true;
      _importStep = step;
      _importDemo = demo;
    });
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
                Text(
                  t.autoNeedsPermission,
                  style: MoneyText.base(
                    p,
                    size: 14.5,
                    w: FontWeight.w700,
                    height: 1.2,
                    tracking: -0.02,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  t.autoNeedsPermissionSub,
                  style: MoneyText.base(
                    p,
                    size: 11.5,
                    w: FontWeight.w500,
                    color: p.ink2,
                    height: 1.25,
                    tracking: 0,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              GestureDetector(
                onTap: _permissionAction,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: kAccent,
                    borderRadius: BorderRadius.circular(Radii.control),
                  ),
                  child: Text(
                    _refused ? t.autoOpenSettings : t.smsEnable,
                    style: MoneyText.base(
                      p,
                      size: 12,
                      w: FontWeight.w700,
                      color: Colors.white,
                      height: 1.1,
                      tracking: 0,
                    ),
                  ),
                ),
              ),
              // If Android will not show the prompt again, the app takes him to
              // the page where the switch lives instead of leaving him to hunt.
              const SizedBox(height: 6),
              GestureDetector(
                onTap: () async {
                  await SmsInbox.openSystemSettings();
                  if (mounted) setState(() {});
                },
                behavior: HitTestBehavior.opaque,
                child: Text(
                  t.smsOpenSettings,
                  style: MoneyText.base(
                    p,
                    size: 10.5,
                    w: FontWeight.w600,
                    color: p.ink3,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// What the phone says, in his words: whether it may read messages, when it
  /// last looked, and how many it got. This is the line that turns "it did not
  /// work" into something he can read back to us.
  /// A time as he reads one: hours and minutes, the same shape as the status
  /// line above it.
  String _clockOf(DateTime at) =>
      '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';

  Widget _smsStatus(Palette p, MoneyStrings t) {
    // Only drawn once reading is allowed, so it never repeats the permission
    // card above it.
    final DateTime? last = SmsInbox.lastCheck;
    final String when = last == null
        ? t.smsNever
        : '${last.hour.toString().padLeft(2, '0')}:${last.minute.toString().padLeft(2, '0')}';
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(Radii.panel),
        border: Border.all(color: p.ring),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.sms_rounded, size: 18, color: p.ink2),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  // Three facts, three titles. The page used to print
                  // "Permission granted" over a card that was telling him the
                  // reader was not safe, and he read the contradiction before
                  // he read anything else.
                  SmsInbox.batteryExempt
                      ? t.smsGranted
                      : t.smsGrantedNotExempt,
                  style: MoneyText.base(
                    p,
                    size: 12.5,
                    w: FontWeight.w600,
                    height: 1.2,
                    tracking: -0.01,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${t.smsLastCheck(when)} · ${t.smsCount(SmsInbox.readCount)}',
                  style: MoneyText.base(
                    p,
                    size: 10.5,
                    w: FontWeight.w500,
                    color: p.ink3,
                    height: 1.25,
                    tracking: 0,
                  ),
                ),
                const SizedBox(height: 4),
                // What the reader is actually doing, not what the switch says:
                // running with the phone's leave, running but killable, or
                // waiting to be turned on. A silent stop must never look like
                // work.
                Text(
                  !widget.store.readerWanted
                      ? t.smsReadsWhenOpen
                      : (SmsInbox.batteryExempt
                            ? t.smsReaderOn
                            : t.smsReaderLimited),
                  style: MoneyText.base(
                    p,
                    size: 10.5,
                    w: FontWeight.w500,
                    color: widget.store.readerWanted && !SmsInbox.batteryExempt
                        ? p.neg
                        : p.ink3,
                    height: 1.3,
                    tracking: 0,
                  ),
                ),
                // Whether a message can reach the app at all as it arrives.
                // The permission to walk the inbox and the permission to be
                // handed a new message are two different grants, and only one
                // of them was ever asked for: this line is what makes the
                // difference visible on the phone instead of in a code read.
                if (!SmsInbox.canReceive) ...<Widget>[
                  const SizedBox(height: 4),
                  GestureDetector(
                    onTap: _permissionAction,
                    behavior: HitTestBehavior.opaque,
                    child: Text(
                      t.smsNoReceive,
                      style: MoneyText.base(
                        p,
                        size: 10.5,
                        w: FontWeight.w600,
                        color: p.neg,
                        height: 1.3,
                        tracking: 0,
                      ),
                    ),
                  ),
                ],
                // What the phone has actually handed over, ever. "Nothing in
                // the ledger" has two causes that look identical on the phone:
                // the message never arrived, or it arrived and could not be
                // written. This line is the difference.
                if (widget.store.readerWanted) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    t.smsReceiverLine(
                      SmsInbox.receiverAt,
                      SmsInbox.receiverCount,
                    ),
                    style: MoneyText.base(
                      p,
                      size: 10.5,
                      w: FontWeight.w500,
                      color: SmsInbox.receiverCount == 0 ? p.neg : p.ink3,
                      height: 1.3,
                      tracking: 0,
                    ),
                  ),
                ],
                // What the last background write actually did. Three facts in
                // one line: how many were waiting, how many were written, and
                // whether there was a session at all - plus the failure's own
                // words when it failed.
                if (widget.store.lastWriteAt != null) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    t.smsWriteLine(
                      _clockOf(widget.store.lastWriteAt!),
                      widget.store.lastQueueSeen,
                      widget.store.lastWriteWrote,
                      widget.store.lastWriteHadSession,
                      widget.store.lastWriteError,
                    ),
                    style: MoneyText.base(
                      p,
                      size: 10.5,
                      w: FontWeight.w600,
                      color: widget.store.lastWriteError.isEmpty
                          ? p.ink3
                          : p.neg,
                      height: 1.3,
                      tracking: 0,
                    ),
                  ),
                ],
                // What the reader itself wrote, and when. This is the line that
                // tells him whether closing the app still records: a time from
                // while it was closed is proof, and a time from the moment he
                // opened it is the catch-up, labelled as such.
                if (widget.store.readerWanted) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    widget.store.lastBackgroundAt == null
                        ? t.smsNoBackgroundYet
                        : t.smsLastBackground(
                            _clockOf(widget.store.lastBackgroundAt!),
                            widget.store.backgroundReadCount,
                          ),
                    style: MoneyText.base(
                      p,
                      size: 10.5,
                      w: FontWeight.w600,
                      color: p.ink2,
                      height: 1.3,
                      tracking: 0,
                    ),
                  ),
                  if (widget.store.lastCatchUpAt != null) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      t.smsCaughtUp(
                        _clockOf(widget.store.lastCatchUpAt!),
                        widget.store.catchUpCount,
                      ),
                      style: MoneyText.base(
                        p,
                        size: 10.5,
                        w: FontWeight.w500,
                        color: p.ink3,
                        height: 1.3,
                        tracking: 0,
                      ),
                    ),
                  ],
                ],
                if (widget.store.readerWanted &&
                    !SmsInbox.batteryExempt) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    t.smsBatteryWhy,
                    style: MoneyText.base(
                      p,
                      size: 10.5,
                      w: FontWeight.w500,
                      color: p.ink3,
                      height: 1.3,
                      tracking: 0,
                    ),
                  ),
                  const SizedBox(height: 6),
                  GestureDetector(
                    onTap: () async {
                      await SmsInbox.requestBatteryExemption();
                      // The answer comes back from the phone's own dialog, so
                      // the state is read again rather than assumed.
                      await SmsInbox.refreshBatteryState();
                      if (mounted) setState(() {});
                    },
                    behavior: HitTestBehavior.opaque,
                    child: Text(
                      t.smsBatteryAllow,
                      style: MoneyText.base(
                        p,
                        size: 11.5,
                        w: FontWeight.w700,
                        color: p.accentText,
                        height: 1.2,
                        tracking: 0,
                      ),
                    ),
                  ),
                  // A phone whose maker keeps this switch on a screen of its
                  // own: the system list does not contain the app at all, so
                  // allowing it there is impossible and the warning comes back.
                  if (SmsInbox.vendorSettingsAvailable) ...<Widget>[
                    const SizedBox(height: 6),
                    GestureDetector(
                      onTap: () async {
                        await SmsInbox.openVendorSettings();
                      },
                      behavior: HitTestBehavior.opaque,
                      child: Text(
                        t.smsVendorSettings,
                        style: MoneyText.base(
                          p,
                          size: 11,
                          w: FontWeight.w600,
                          color: p.ink2,
                          height: 1.2,
                          tracking: 0,
                        ),
                      ),
                    ),
                  ],
                ],
                if (last != null) ...<Widget>[
                  const SizedBox(height: 2),
                  // What the phone actually said about the last read: refused,
                  // failed with this message, or read and found nothing. The
                  // page used to infer a cause from a count and printed one it
                  // had never been told.
                  Text(
                    SmsInbox.lastOutcome == SmsRead.error
                        ? t.smsReadFailed(SmsInbox.lastError)
                        : SmsInbox.lastOutcome == SmsRead.noPermission
                        ? t.smsNoPermissionAtRead
                        : (SmsInbox.scannedCount == 0
                              ? t.smsNothingAtAll
                              : t.smsScanLine(
                                  SmsInbox.scannedCount,
                                  SmsInbox.otpDropped,
                                  SmsInbox.withAmountCount,
                                  SmsInbox.noAmountCount,
                                  SmsInbox.unreturnedCount,
                                )),
                    style: MoneyText.base(
                      p,
                      size: 10.5,
                      w: FontWeight.w500,
                      color: p.ink3,
                      height: 1.3,
                      tracking: 0,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The rows that were written without a confirmed account, one tap from the
  /// account they belong to. A row he ignores stays exactly as it is.
  Widget _reviewRows(Palette p, MoneyStrings t, BuildContext context) {
    final List<Entry> rows = widget.store.smsNeedsReview;
    return Container(
      decoration: BoxDecoration(
        color: p.surface2,
        borderRadius: BorderRadius.circular(Radii.panel),
        border: Border.all(color: p.rim),
      ),
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 13, 16, 6),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    t.smsReviewTitle,
                    style: MoneyText.base(
                      p,
                      size: 13,
                      w: FontWeight.w700,
                      color: p.ink,
                      height: 1.2,
                      tracking: -0.01,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 11),
            child: Text(
              t.smsReviewHint,
              style: MoneyText.base(
                p,
                size: 11.5,
                w: FontWeight.w500,
                color: p.ink2,
                height: 1.35,
              ),
            ),
          ),
          for (final Entry e in rows.take(5)) ...<Widget>[
            Divider(height: 1, color: p.rim),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          e.merchant.isEmpty ? e.description : e.merchant,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: MoneyText.base(
                            p,
                            size: 12.5,
                            w: FontWeight.w600,
                            color: p.ink,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${formatMoney(e.amount)} · ${shortDate(e.date, ar: t.ar)}',
                          style: MoneyText.base(
                            p,
                            size: 11,
                            w: FontWeight.w500,
                            color: p.ink2,
                            height: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Clearing a row he does not want is his, not ours: a row
                  // that sits here forever is a nag with no way out.
                  GestureDetector(
                    onTap: () => _dismissReview(e),
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: p.ink2,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => _pickAccount(e, context, p, t),
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: p.accentWash,
                        borderRadius: BorderRadius.circular(Radii.chip),
                      ),
                      child: Text(
                        t.smsReviewPick,
                        style: MoneyText.base(
                          p,
                          size: 11.5,
                          w: FontWeight.w700,
                          color: p.accentText,
                          height: 1.2,
                        ),
                      ),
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

  /// He cleared the row. The message it came from is remembered as dismissed,
  /// so the next read does not put it back.
  Future<void> _dismissReview(Entry e) async {
    final String? error = await widget.store.dismissReviewRow(e.id);
    if (!mounted || error == null || error.isEmpty) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(error)),
    );
  }

  /// One tap: which account does this row belong to?
  Future<void> _pickAccount(
    Entry e,
    BuildContext context,
    Palette p,
    MoneyStrings t,
  ) async {
    final List<Account> accounts = widget.store.data.accounts;
    if (accounts.isEmpty) return;
    final String? id = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheet) =>
          _AccountPickerSheet(accounts: accounts, p: p, t: t),
    );
    if (id != null && id.isNotEmpty) {
      await widget.store.setEntryAccount(e.id, id);
    }
  }

  /// When the queue has something in it, this is the only part of the page
  /// that wants an action, so it is the loudest thing on the page.
  Widget _queue(
    Palette p,
    MoneyStrings t,
    List<HeldSms> held,
    BuildContext context,
  ) {
    // One row per sender, not one per message. Nine messages from one bank is
    // one decision to make, not nine, and the row says how many are waiting.
    final List<HeldSms> rows = <HeldSms>[];
    final Map<String, int> counts = <String, int>{};
    for (final HeldSms h in held) {
      final String key = '${senderKey(h.sender)}|${h.reason}';
      if (counts.containsKey(key)) {
        counts[key] = (counts[key] ?? 1) + 1;
        continue;
      }
      counts[key] = 1;
      rows.add(h);
    }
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
                  child: Text(
                    t.autoQueueTitle(held.length),
                    style: MoneyText.base(
                      p,
                      size: 13,
                      w: FontWeight.w700,
                      color: p.accentText,
                      height: 1.2,
                      tracking: -0.01,
                    ),
                  ),
                ),
              ],
            ),
          ),
          for (final HeldSms h in rows) ...<Widget>[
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
                        child: Text(
                          h.body,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: MoneyText.base(
                            p,
                            size: 12.5,
                            w: FontWeight.w500,
                            color: p.ink,
                            height: 1.3,
                            tracking: 0,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      GestureDetector(
                        onTap: () => h.reason == 'sender not allowed'
                            ? _linkAndAdd(p, t, h)
                            : _teach(p, t, h),
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: kAccent,
                            borderRadius: BorderRadius.circular(Radii.control),
                          ),
                          child: Text(
                            h.reason == 'sender not allowed'
                                ? t.autoLinkAndAdd
                                : t.autoTeach,
                            style: MoneyText.base(
                              p,
                              size: 11.5,
                              w: FontWeight.w700,
                              color: Colors.white,
                              height: 1.1,
                              tracking: 0,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      // Not everything is a transaction. An advert or a prize
                      // text should leave the list without being taught a rule.
                      GestureDetector(
                        onTap: () async {
                          final int dropped = await widget.store.ignoreSender(
                            h.sender,
                          );
                          if (!mounted) return;
                          setState(() {});
                          widget.store.showToast(t.autoIgnored(dropped));
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 8,
                          ),
                          child: Text(
                            t.autoIgnore,
                            style: MoneyText.base(
                              p,
                              size: 11,
                              w: FontWeight.w600,
                              color: p.ink3,
                              height: 1.1,
                              tracking: 0,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${h.sender} · ${_hm(h.at)} · ${t.teachWhy(h.reason)}'
                    '${(counts['${senderKey(h.sender)}|${h.reason}'] ?? 1) > 1 ? ' · ${t.autoMoreWaiting((counts['${senderKey(h.sender)}|${h.reason}'] ?? 1) - 1)}' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MoneyText.base(
                      p,
                      size: 10.5,
                      w: FontWeight.w500,
                      color: p.ink3,
                      height: 1.1,
                      tracking: 0,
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

  /// The web page's "Link and add": one tap records the sender on the bank and
  /// writes this message into the account he picks, so the next message from
  /// the same sender is read without asking.
  /// Accepting a sender that is not on any bank's list: one sheet that shows
  /// the sender and the message, takes the bank and the account, and saves the
  /// link and the rule together.
  ///
  /// The old one asked for an account alone, in a sheet that could fail without
  /// saying anything - the button looked dead. Every failure now ends in a line
  /// on the screen.
  Future<void> _linkAndAdd(Palette p, MoneyStrings t, HeldSms h) async {
    // The message carries its currency, so only an account in that currency can
    // hold it. Without this a CIB message - pounds - could be filed into a
    // dollar account at the same number.
    final List<Account> accounts = widget.store.data.accountsInCurrency(
      h.currency,
    );
    if (accounts.isEmpty) {
      widget.store.showToast(t.autoLinkNoAccount);
      return;
    }
    try {
      final AutoBank? claimed = widget.store.auto.forMessage(h.sender, h.body);
      final List<AutoBank> banks = widget.store.auto.banks;
      String bankId = claimed?.id ?? (banks.isEmpty ? '' : banks.first.id);
      // The bank's own account if it has one. An empty string is "none", not a
      // value: `??` would keep it and the link would write a sender with no
      // account behind it, which is the bug this line used to have.
      final String bankAccount = bankId.isEmpty
          ? ''
          : (widget.store.bankFor(bankId)?.accountId ?? '');
      String accountId = bankAccount.isNotEmpty
          ? bankAccount
          : accounts.first.id;
      bool outgoing = true;
      bool saved = false;

      await showModalBottomSheet<void>(
        useSafeArea: true,
        context: context,
        isScrollControlled: true,
        // A sheet is a sheet on a desk too: it keeps a reading width and
        // sits in the middle of the window instead of running edge to edge.
        constraints: const BoxConstraints(maxWidth: 560),
        backgroundColor: Colors.transparent,
        builder: (BuildContext ctx) => Directionality(
          textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
          child: StatefulBuilder(
            builder:
                (
                  BuildContext ctx,
                  void Function(void Function()) setSheet,
                ) => Container(
                  padding: EdgeInsets.fromLTRB(
                    Space.page,
                    18,
                    Space.page,
                    20 + bottomInset(ctx),
                  ),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(22),
                    ),
                    border: Border.all(color: p.ring),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        t.autoLinkAndAdd,
                        style: MoneyText.base(
                          p,
                          size: 17,
                          w: FontWeight.w700,
                          height: 1.2,
                          tracking: -0.01,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${h.sender} · ${h.amount > 0 ? formatMoney(h.amount) : t.autoNoAmountShort}',
                        style: MoneyText.base(
                          p,
                          size: 11.5,
                          w: FontWeight.w500,
                          color: p.ink3,
                          height: 1.25,
                          tracking: 0,
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (banks.isNotEmpty) ...<Widget>[
                        Text(
                          t.autoWhichBank.toUpperCase(),
                          style: MoneyText.label(p),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: <Widget>[
                            for (final AutoBank b in banks)
                              _pickChip(p, b.name(t.ar), b.id == bankId, () {
                                setSheet(() {
                                  bankId = b.id;
                                  final String? linked = b.accountId.isEmpty
                                      ? null
                                      : b.accountId;
                                  if (linked != null) accountId = linked;
                                });
                              }),
                          ],
                        ),
                        const SizedBox(height: 14),
                      ],
                      Text(
                        t.autoWhichAccount.toUpperCase(),
                        style: MoneyText.label(p),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: <Widget>[
                          for (final Account a in accounts)
                            _pickChip(
                              p,
                              a.name,
                              a.id == accountId,
                              () => setSheet(() => accountId = a.id),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: _pickChip(
                              p,
                              t.autoMoneyOut,
                              outgoing,
                              () => setSheet(() => outgoing = true),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _pickChip(
                              p,
                              t.autoMoneyIn,
                              !outgoing,
                              () => setSheet(() => outgoing = false),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _bigButton(p, t.autoLinkAndAdd, () async {
                        try {
                          await widget.store.linkHeld(
                            h.id,
                            outgoing: outgoing,
                            accountId: accountId,
                            bankId: bankId,
                          );
                          saved = true;
                        } catch (e) {
                          widget.store.showToast('$e');
                        }
                        if (!ctx.mounted) return;
                        Navigator.of(ctx).pop();
                      }),
                    ],
                  ),
                ),
          ),
        ),
      );
      if (!mounted) return;
      setState(() {});
      if (saved) widget.store.showToast(t.autoLinkToast);
    } catch (e) {
      widget.store.showToast('$e');
    }
  }

  Future<void> _teach(Palette p, MoneyStrings t, HeldSms h) async {
    final bool? saved = await showModalBottomSheet<bool>(
      useSafeArea: true,
      context: context,
      isScrollControlled: true,
      // A sheet is a sheet on a desk too: it keeps a reading width and
      // sits in the middle of the window instead of running edge to edge.
      constraints: const BoxConstraints(maxWidth: 560),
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
          Text(
            t.autoQueueEmpty,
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
    );
  }

  /// Import is a deliberate act: it never runs by itself, so it is a row with
  /// its own button rather than a switch.
  Widget _import(Palette p, MoneyStrings t) {
    return Container(
      padding: EdgeInsets.fromLTRB(14, 13, 14, _importOpen ? 8 : 13),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(Radii.panel),
        border: Border.all(color: p.ring),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.history_rounded, size: 19, color: p.ink2),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      t.autoImportTitle,
                      style: MoneyText.base(
                        p,
                        size: 13.5,
                        w: FontWeight.w600,
                        height: 1.2,
                        tracking: -0.01,
                      ),
                    ),
                    if (!_importOpen) ...<Widget>[
                      const SizedBox(height: 3),
                      Text(
                        t.autoImportSub,
                        style: MoneyText.base(
                          p,
                          size: 11,
                          w: FontWeight.w500,
                          color: p.ink3,
                          height: 1.2,
                          tracking: 0,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _importOpen
                    ? () => setState(() => _importOpen = false)
                    : () => _openImport(p, t),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  width: _importOpen ? 34 : null,
                  height: _importOpen ? 34 : null,
                  alignment: Alignment.center,
                  padding: _importOpen
                      ? EdgeInsets.zero
                      : const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                  decoration: BoxDecoration(
                    color: p.surface2,
                    borderRadius: BorderRadius.circular(Radii.control),
                    border: Border.all(color: p.ring),
                  ),
                  child: _importOpen
                      ? Icon(Icons.close_rounded, size: 17, color: p.ink2)
                      : Text(
                          t.autoImportAction,
                          style: MoneyText.base(
                            p,
                            size: 12,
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
          if (_importOpen) ...<Widget>[
            const SizedBox(height: 6),
            Divider(height: 1, color: p.ring),
            const SizedBox(height: 6),
            _ImportSheet(
              key: ValueKey<String>('import-${_importStep}-$_importDemo'),
              store: widget.store,
              p: p,
              t: t,
              step: _importStep,
              range: reviewImportRange,
              demo: _importDemo,
              onClose: () => setState(() => _importOpen = false),
              onDone: () {
                if (!mounted) return;
                // The result dialog has already said what was written. The
                // section closes and says nothing more.
                setState(() => _importOpen = false);
              },
            ),
          ],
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
  const _ImportSheet({
    super.key,
    required this.store,
    required this.p,
    required this.t,
    this.step = 0,
    this.range = 1,
    this.demo = false,
    this.onClose,
    this.onDone,
  });
  final MoneyStore store;
  final Palette p;
  final MoneyStrings t;
  final int step;

  /// The FROM WHEN range it opens on, as the chips' index.
  final int range;

  /// Collapses the section back to its row. Present at every step, so there is
  /// always a way out that is not a drag handle.
  final VoidCallback? onClose;

  /// Called once the entries are written and the result has been read.
  final VoidCallback? onDone;

  /// Review hook only: this box has no phone to read, so the sheet is fed the
  /// seeded banks' own senders to show the candidate list it would show.
  final bool demo;

  @override
  State<_ImportSheet> createState() => _ImportSheetState();
}

class _ImportSheetState extends State<_ImportSheet> {
  /// 0 is the range, 1 is the senders.
  late int _step = widget.step;
  late int _range = widget.range >= 0 ? widget.range : 1;
  late final Set<String> _chosen = <String>{
    for (final SmsSource s in widget.store.sms.sources) s.sender,
    for (final HeldSms h in widget.store.sms.held) senderKey(h.sender),
  };
  bool _busy = false;
  String _note = '';

  /// What the read found, once it has run. Nothing is written until he ticks
  /// and adds: the scan is the same look the web page takes.
  List<ImportCandidate> _cands = const <ImportCandidate>[];

  /// What the last press of Import actually read, so the screen can say it.
  int _readCount = -1;
  final Set<String> _picked = <String>{};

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
    // The range decides the list, so the list is built for the range he is
    // looking at and rebuilt whenever he changes it.
    if (widget.demo && widget.step >= 2) {
      _demoCandidates();
    } else if (widget.demo) {
      _demoSenders();
    } else {
      _scan();
    }
  }

  /// Review hook: a batch the reader would see on a phone, so the pick list can
  /// be looked at without one. Nothing here runs on the device: it is only
  /// reached from `?import=candidates|after`.
  ///
  /// The batch carries one purchase twice, once from the bank and once from the
  /// wallet, which is the case the dedupe has to collapse into a single row.
  Future<void> _demoCandidates() async {
    final DateTime now = DateTime.now();
    final List<AutoBank> banks = widget.store.auto.banks;
    if (banks.isEmpty) return;
    final AutoBank bank = banks.first;
    const String bankSender = 'CIB';
    if (!bank.accepts(bankSender)) bank.senders.add(bankSender);
    String? walletSender;
    if (banks.length > 1) {
      final AutoBank wallet = banks[1];
      walletSender = 'Telda';
      if (!wallet.accepts(walletSender)) wallet.senders.add(walletSender);
    }
    final List<SmsMessage> demo = <SmsMessage>[
      SmsMessage(
        address: bankSender,
        body: 'CIB: Purchase of EGP 250.00 at SPINNEYS on 14/12/2026.',
        date: now.subtract(const Duration(days: 2)),
        isOtpOnly: false,
      ),
      SmsMessage(
        address: bankSender,
        body: 'CIB: Purchase of EGP 90.00 at UBER on 15/12/2026.',
        date: now.subtract(const Duration(days: 1)),
        isOtpOnly: false,
      ),
      SmsMessage(
        address: bankSender,
        body: 'CIB: Transfer of EGP 1200.00 to AHMED received on 10/12/2026.',
        date: now.subtract(const Duration(days: 6)),
        isOtpOnly: false,
      ),
    ];
    if (walletSender != null) {
      demo.add(
        SmsMessage(
          address: walletSender,
          body: 'Telda: EGP 250.00 at SPINNEYS on 14/12/2026.',
          date: now.subtract(const Duration(days: 2, minutes: -3)),
          isOtpOnly: false,
        ),
      );
    }
    final List<ImportCandidate> found = widget.store.scanImport(demo);
    if (!mounted) return;
    setState(() {
      _cands = found;
      _picked
        ..clear()
        ..addAll(<String>[
          for (final ImportCandidate c in found)
            if (!c.dup && !c.noAccount) c.dedupeKey,
        ]);
      _step = 2;
    });
  }

  /// Review hook: senders with dates, so the range can be seen to change the
  /// counts without a phone. Never reached on a device.
  static final List<MapEntry<String, DateTime>> _demoInbox =
      <MapEntry<String, DateTime>>[
        MapEntry<String, DateTime>('CIB', DateTime.now()),
        MapEntry<String, DateTime>(
          'CIB',
          DateTime.now().subtract(const Duration(days: 3)),
        ),
        MapEntry<String, DateTime>(
          'CIB',
          DateTime.now().subtract(const Duration(days: 20)),
        ),
        MapEntry<String, DateTime>(
          'CIB',
          DateTime.now().subtract(const Duration(days: 200)),
        ),
        MapEntry<String, DateTime>(
          'Telda',
          DateTime.now().subtract(const Duration(days: 2)),
        ),
        MapEntry<String, DateTime>(
          'Telda',
          DateTime.now().subtract(const Duration(days: 40)),
        ),
        MapEntry<String, DateTime>(
          'NBE',
          DateTime.now().subtract(const Duration(days: 5)),
        ),
        MapEntry<String, DateTime>(
          'NBE',
          DateTime.now().subtract(const Duration(days: 120)),
        ),
        MapEntry<String, DateTime>(
          'Vodafone Cash',
          DateTime.now().subtract(const Duration(days: 300)),
        ),
      ];

  void _demoSenders() {
    final DateTime? since = _since;
    final Map<String, int> counts = <String, int>{};
    final List<String> order = <String>[];
    for (final MapEntry<String, DateTime> e in _demoInbox) {
      if (since != null && e.value.isBefore(since)) continue;
      if (!counts.containsKey(e.key)) order.add(e.key);
      counts[e.key] = (counts[e.key] ?? 0) + 1;
    }
    setState(() {
      _found = <SmsSenderCount>[
        for (final String a in order) SmsSenderCount(a, counts[a] ?? 0),
      ];
      _chosen
        ..clear()
        ..addAll(order);
      _scanning = false;
    });
  }

  /// Rebuilds the sender list for the range he is on: the phone when there is
  /// one, the dated demo inbox in a review build.
  void _refreshSenders() {
    if (widget.demo) {
      _demoSenders();
      return;
    }
    _scan();
  }

  Future<void> _scan() async {
    setState(() => _scanning = true);
    await SmsInbox.refreshPermission();
    final List<SmsSenderCount> found = SmsInbox.granted
        ? await SmsInbox.scanSenders(since: _since)
        : const <SmsSenderCount>[];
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
            if (widget.store.data.matchAccount(s.address).account != null ||
                looksLikeBankSender(s.address))
              s.address,
        ]);
    });
  }

  /// A sender as he should see it: the account it names, or the sender itself,
  /// with how many messages it holds.
  String _senderLabel(SmsSenderCount s) {
    final Account? match = widget.store.data.matchAccount(s.address).account;
    final String who = match?.name ?? s.address;
    return '$who · ${formatCount(s.count)}';
  }

  /// What can actually be added: rows that are not already in the ledger and
  /// have an account to go into. The heading counts these, so it says the same
  /// thing as the button under the list, which counts what is ticked.
  int get _addable =>
      _cands.where((ImportCandidate c) => !c.dup && !c.noAccount).length;

  DateTime? get _since {
    final int d = _days[_range];
    if (d == 0) return null;
    final DateTime now = DateTime.now();
    return DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: d - 1));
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
      // The body line already says why the list is empty; repeating it in red
      // below is the screen talking to itself.
      setState(
        () => _note = _found.isEmpty
            ? (_scanRefused ? widget.t.importNothingRead : '')
            : widget.t.importNoneChosen,
      );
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
    final List<ImportCandidate> found = widget.store.scanImport(got);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _readCount = got.length;
      _cands = found;
      // What can be added starts ticked; what is already in the ledger, or has
      // no account to go into, cannot be ticked at all.
      _picked
        ..clear()
        ..addAll(<String>[
          for (final ImportCandidate c in found)
            if (!c.dup && !c.noAccount) c.dedupeKey,
        ]);
      _step = 2;
    });
  }

  Future<void> _commit() async {
    final List<ImportCandidate> picked = <ImportCandidate>[
      for (final ImportCandidate c in _cands)
        if (_picked.contains(c.dedupeKey)) c,
    ];
    if (picked.isEmpty) {
      setState(() => _note = widget.t.importNothingPicked);
      return;
    }
    setState(() {
      _busy = true;
      _note = '';
    });
    final int already = _cands.where((ImportCandidate c) => c.dup).length;
    final int bad = _cands
        .where((ImportCandidate c) => !c.dup && c.noAccount)
        .length;
    final int wrote = await widget.store.commitImport(picked);
    // The dialog speaks after the account has answered, not after the write.
    // It used to count rows it had just put in memory, and ten of them were
    // refused and taken off the list while it said "Added 10 entries".
    await widget.store.afterSave;
    if (!mounted) return;
    // What the account holds, not what the loop wrote. A row it refused is
    // still on the list and marked; the dialog says so in the database's own
    // words instead of calling it added.
    final int landed = widget.store.lastImportLanded;
    final int refused = wrote - landed;
    final String said = refused > 0
        ? '${widget.t.importResult(landed, already, bad)}\n\n'
              '${widget.t.importRefused(refused)}\n${widget.store.syncNotice}'
        : widget.t.importResult(landed, already, bad);
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => Directionality(
        textDirection: widget.t.ar ? TextDirection.rtl : TextDirection.ltr,
        child: AlertDialog(
          backgroundColor: widget.p.sheet,
          title: Text(
            widget.t.importDone(landed),
            style: MoneyText.base(
              widget.p,
              size: 16,
              w: FontWeight.w700,
              height: 1.2,
              tracking: -0.01,
            ),
          ),
          content: Text(
            said,
            style: MoneyText.base(
              widget.p,
              size: 12.5,
              color: widget.p.ink2,
              height: 1.45,
              tracking: 0,
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                widget.t.importClose,
                style: MoneyText.base(
                  widget.p,
                  size: 13,
                  w: FontWeight.w700,
                  color: widget.p.accentText,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (widget.onDone != null) {
      widget.onDone!();
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = widget.p;
    final MoneyStrings t = widget.t;
    final List<SmsSource> known = widget.store.sms.sources;
    final List<SmsSenderCount> found = _found;
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        // In place on the page, not a sheet: the card around it already carries
        // the surface, the border and the corners.
        padding: const EdgeInsets.fromLTRB(2, 0, 2, 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const SizedBox(height: 2),
            if (_step == 0) ...<Widget>[
              Text(t.importPeriod.toUpperCase(), style: MoneyText.label(p)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (int i = 0; i < _days.length; i++)
                    _chip(
                      p,
                      i == _range ? _label(i, t) : _label(i, t),
                      i == _range,
                      () {
                        if (i == _range) return;
                        setState(() => _range = i);
                        _refreshSenders();
                      },
                    ),
                ],
              ),
              const SizedBox(height: 18),
              _primary(p, t.importNext, () {
                setState(() => _step = 1);
                _refreshSenders();
              }),
            ] else if (_step == 2) ...<Widget>[
              // A heading and a line that say the same words is the screen
              // talking to itself: the count heads the list, and when there is
              // no list the one line is the whole message.
              if (_readCount >= 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    t.importReadLine(_readCount, _addable),
                    style: MoneyText.base(
                      p,
                      size: 11,
                      w: FontWeight.w500,
                      color: p.ink3,
                      height: 1.25,
                      tracking: 0,
                    ),
                  ),
                ),
              if (_cands.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          t.importFound(_addable).toUpperCase(),
                          style: MoneyText.label(p),
                        ),
                      ),
                      // Nothing ticked, nothing to clear: the link would be an
                      // action that does nothing.
                      if (_picked.isNotEmpty)
                        GestureDetector(
                          onTap: () => setState(() => _picked.clear()),
                          behavior: HitTestBehavior.opaque,
                          child: Text(
                            t.importClearTicks,
                            style: MoneyText.base(
                              p,
                              size: 11,
                              w: FontWeight.w600,
                              color: p.accentText,
                              height: 1.2,
                              tracking: 0,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              if (_cands.isEmpty)
                Text(
                  _readCount >= 0
                      ? t.importNothingNew(_readCount)
                      : t.importFound(0),
                  style: MoneyText.base(
                    p,
                    size: 12,
                    w: FontWeight.w500,
                    color: p.ink3,
                    height: 1.3,
                    tracking: 0,
                  ),
                )
              else ...<Widget>[
                // The heading row above already prints the count; printing it
                // again here had the screen say the same words twice.
                Container(
                  constraints: const BoxConstraints(maxHeight: 300),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _cands.length,
                    separatorBuilder: (_, __) =>
                        Divider(height: 1, color: p.ring),
                    itemBuilder: (BuildContext ctx, int i) =>
                        _candRow(p, t, _cands[i]),
                  ),
                ),
              ],
              if (_note.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  _note,
                  style: MoneyText.base(
                    p,
                    size: 11.5,
                    w: FontWeight.w600,
                    color: p.neg,
                    height: 1.3,
                    tracking: 0,
                  ),
                ),
              ] else if (_picked.isEmpty && _cands.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  t.importTickHint,
                  style: MoneyText.base(
                    p,
                    size: 11.5,
                    w: FontWeight.w500,
                    color: p.ink3,
                    height: 1.3,
                    tracking: 0,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Expanded(
                    child: GestureDetector(
                      onTap: _busy ? null : () => setState(() => _step = 1),
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        height: 46,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: p.surface2,
                          borderRadius: BorderRadius.circular(Radii.control),
                          border: Border.all(color: p.ring),
                        ),
                        child: Text(
                          t.importSenders,
                          style: MoneyText.base(
                            p,
                            size: 12.5,
                            w: FontWeight.w600,
                            color: p.ink2,
                            height: 1.1,
                            tracking: 0,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: _primary(
                      p,
                      t.importCommit(_picked.length),
                      _commit,
                      enabled: _picked.isNotEmpty,
                    ),
                  ),
                ],
              ),
            ] else ...<Widget>[
              Text(t.importSenders.toUpperCase(), style: MoneyText.label(p)),
              const SizedBox(height: 10),
              if (found.isEmpty)
                Text(
                  _scanning
                      ? t.smsReading
                      : (known.isEmpty
                            ? t.smsNothingAtAll
                            : t.autoAccountsEmpty),
                  style: MoneyText.base(
                    p,
                    size: 12,
                    w: FontWeight.w500,
                    color: p.ink3,
                    height: 1.3,
                    tracking: 0,
                  ),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    _chip(
                      p,
                      t.importAllSenders,
                      _chosen.length == found.length,
                      () {
                        setState(() {
                          if (_chosen.length == found.length) {
                            _chosen.clear();
                          } else {
                            _chosen
                              ..clear()
                              ..addAll(
                                found.map((SmsSenderCount s) => s.address),
                              );
                          }
                        });
                      },
                    ),
                    for (final SmsSenderCount s in found)
                      _chip(
                        p,
                        _senderLabel(s),
                        _chosen.contains(s.address),
                        () {
                          setState(() {
                            if (!_chosen.remove(s.address))
                              _chosen.add(s.address);
                          });
                        },
                      ),
                  ],
                ),
              const SizedBox(height: 12),
              // What he is about to do, in his two choices.
              Text(
                t.importSummary(_rangeLabel(t), _chosen.length),
                style: MoneyText.base(
                  p,
                  size: 11.5,
                  w: FontWeight.w500,
                  color: p.ink3,
                  height: 1.3,
                  tracking: 0,
                ),
              ),
              if (_note.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  _note,
                  style: MoneyText.base(
                    p,
                    size: 11.5,
                    w: FontWeight.w600,
                    color: p.neg,
                    height: 1.3,
                    tracking: 0,
                  ),
                ),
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
                        child: Text(
                          t.importPeriod,
                          style: MoneyText.base(
                            p,
                            size: 12.5,
                            w: FontWeight.w600,
                            color: p.ink2,
                            height: 1.1,
                            tracking: 0,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(flex: 2, child: _primary(p, t.importRun, _run)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// One old message as he will judge it: what it is, when, which account, and
  /// the reason it cannot be ticked when it cannot.
  Widget _candRow(Palette p, MoneyStrings t, ImportCandidate c) {
    final bool on = _picked.contains(c.dedupeKey);
    final bool dead = c.dup || c.noAccount;
    final String who =
        widget.store.data.accountOf(c.accountId)?.name ?? c.bankName;
    final String when = localizeDigits('${c.when.day}/${c.when.month}');
    return GestureDetector(
      onTap: dead
          ? null
          : () => setState(() {
              if (!_picked.remove(c.dedupeKey)) _picked.add(c.dedupeKey);
            }),
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: <Widget>[
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: on ? kAccent : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: on ? kAccent : p.ring, width: 1.5),
              ),
              child: on
                  ? Icon(Icons.check_rounded, size: 14, color: Colors.white)
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '${c.merchant} · ${when}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MoneyText.base(
                      p,
                      size: 12.5,
                      w: FontWeight.w600,
                      color: dead ? p.ink3 : p.ink,
                      height: 1.2,
                      tracking: -0.01,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    dead ? (c.dup ? t.importAlready : t.importNoAccount) : who,
                    style: MoneyText.base(
                      p,
                      size: 11,
                      w: FontWeight.w500,
                      color: p.ink3,
                      height: 1.2,
                      tracking: 0,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              localizeDigits(
                '${c.outgoing ? '-' : '+'}${c.amount.toStringAsFixed(c.amount == c.amount.roundToDouble() ? 0 : 2)}',
              ),
              style: MoneyText.base(
                p,
                size: 12.5,
                w: FontWeight.w700,
                color: dead ? p.ink3 : (c.outgoing ? p.ink : p.pos),
                height: 1.2,
                tracking: 0,
              ),
            ),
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
        child: Text(
          label,
          style: MoneyText.base(
            p,
            size: 12,
            w: FontWeight.w600,
            color: on ? p.accentText : p.ink2,
            height: 1.1,
            tracking: 0,
          ),
        ),
      ),
    );
  }

  /// The sheet's one strong action. It goes quiet rather than answering a tap
  /// it cannot honour: a button that looks ready and then refuses is the same
  /// shape as a control that does nothing at all.
  Widget _primary(
    Palette p,
    String label,
    VoidCallback tap, {
    bool enabled = true,
  }) {
    final bool live = enabled && !_busy;
    return GestureDetector(
      onTap: live ? tap : null,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: live ? kAccent : p.surface2,
          borderRadius: BorderRadius.circular(Radii.control),
          border: live ? null : Border.all(color: p.ring),
        ),
        child: Text(
          _busy ? '…' : label,
          style: MoneyText.base(
            p,
            size: 13,
            w: FontWeight.w700,
            color: live ? Colors.white : p.ink3,
            height: 1.1,
            tracking: 0,
          ),
        ),
      ),
    );
  }
}

/// The teach sheet: the message, what was missing, and the few fields he has
/// to fill for it to become an entry. The reader's own reading is prefilled
/// wherever it got that far, so he never retypes what the app already knows.
class _TeachSheet extends StatefulWidget {
  const _TeachSheet({
    required this.store,
    required this.held,
    required this.p,
    required this.t,
  });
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
  late final TextEditingController _merchant = TextEditingController(
    text: widget.held.merchant,
  );
  late bool _outgoing = true;
  late String _accountId = _defaultAccount();
  String _error = '';

  /// The account the sender is linked to, and nothing else. An unlinked
  /// sender starts with no account chosen, so the row cannot land on a
  /// balance he did not pick.
  String _defaultAccount() {
    final SmsSource? s = widget.store.sms.forSender(widget.held.sender);
    if (s != null &&
        widget.store.data.accounts.any((Account a) => a.id == s.accountId))
      return s.accountId;
    return '';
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
    if (_accountId.isEmpty) {
      setState(() => _error = widget.t.teachAccountNeeded);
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
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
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
              t.teachTitle,
              style: MoneyText.base(
                p,
                size: 17,
                w: FontWeight.w700,
                height: 1.2,
                tracking: -0.01,
              ),
            ),
            const SizedBox(height: 10),
            // The message itself, so he is teaching this text and not a
            // summary of it.
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(
                color: p.surface2,
                borderRadius: BorderRadius.circular(Radii.control),
                border: Border.all(color: p.ring),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    widget.held.body,
                    style: MoneyText.base(
                      p,
                      size: 12,
                      w: FontWeight.w500,
                      color: p.ink,
                      height: 1.35,
                      tracking: 0,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${widget.held.sender} · ${t.teachWhy(widget.held.reason)}',
                    style: MoneyText.base(
                      p,
                      size: 10.5,
                      w: FontWeight.w500,
                      color: p.ink3,
                      height: 1.1,
                      tracking: 0,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(t.teachAmount.toUpperCase(), style: MoneyText.label(p)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: p.surface2,
                borderRadius: BorderRadius.circular(Radii.control),
                border: Border.all(color: _error.isEmpty ? p.ring : p.neg),
              ),
              child: TextField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                style: MoneyText.base(
                  p,
                  size: 15,
                  w: FontWeight.w600,
                  height: 1.2,
                  tracking: 0,
                ),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 13),
                  hintText: '0',
                  hintStyle: MoneyText.base(
                    p,
                    size: 15,
                    w: FontWeight.w500,
                    color: p.ink3,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
              ),
            ),
            if (_error.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                _error,
                style: MoneyText.base(
                  p,
                  size: 11,
                  w: FontWeight.w600,
                  color: p.neg,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
            ],
            const SizedBox(height: 14),
            Text(t.teachDirection.toUpperCase(), style: MoneyText.label(p)),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: _seg(
                    p,
                    t.teachOut,
                    _outgoing,
                    () => setState(() => _outgoing = true),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _seg(
                    p,
                    t.teachIn,
                    !_outgoing,
                    () => setState(() => _outgoing = false),
                  ),
                ),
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: a.id == _accountId ? p.accentWash : p.surface2,
                        borderRadius: BorderRadius.circular(Radii.control),
                        border: Border.all(
                          color: a.id == _accountId ? p.accentLine : p.ring,
                        ),
                      ),
                      child: Text(
                        a.name,
                        style: MoneyText.base(
                          p,
                          size: 12,
                          w: FontWeight.w600,
                          color: a.id == _accountId ? p.accentText : p.ink2,
                          height: 1.1,
                          tracking: 0,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text(t.teachMerchant.toUpperCase(), style: MoneyText.label(p)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: p.surface2,
                borderRadius: BorderRadius.circular(Radii.control),
                border: Border.all(color: p.ring),
              ),
              child: TextField(
                controller: _merchant,
                style: MoneyText.base(
                  p,
                  size: 14,
                  w: FontWeight.w500,
                  height: 1.2,
                  tracking: 0,
                ),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 13),
                  hintText: widget.held.sender,
                  hintStyle: MoneyText.base(
                    p,
                    size: 14,
                    w: FontWeight.w500,
                    color: p.ink3,
                    height: 1.2,
                    tracking: 0,
                  ),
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
                      child: Text(
                        t.teachSkip,
                        style: MoneyText.base(
                          p,
                          size: 13,
                          w: FontWeight.w600,
                          color: p.ink2,
                          height: 1.1,
                          tracking: 0,
                        ),
                      ),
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
                      decoration: BoxDecoration(
                        color: kAccent,
                        borderRadius: BorderRadius.circular(Radii.control),
                      ),
                      child: Text(
                        t.teachSave,
                        style: MoneyText.base(
                          p,
                          size: 13,
                          w: FontWeight.w700,
                          color: Colors.white,
                          height: 1.1,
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
        child: Text(
          label,
          style: MoneyText.base(
            p,
            size: 13,
            w: FontWeight.w700,
            color: on ? p.accentText : p.ink2,
            height: 1.1,
            tracking: 0,
          ),
        ),
      ),
    );
  }
}

/// The accounts, as one row of chips. Used where the app needs him to say
/// which account a row belongs to, and nowhere else.
class _AccountPickerSheet extends StatelessWidget {
  const _AccountPickerSheet({
    required this.accounts,
    required this.p,
    required this.t,
  });

  final List<Account> accounts;
  final Palette p;
  final MoneyStrings t;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(Radii.panel),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(t.teachAccount.toUpperCase(), style: MoneyText.label(p)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final Account a in accounts)
                GestureDetector(
                  onTap: () => Navigator.of(context).pop(a.id),
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: p.surface2,
                      borderRadius: BorderRadius.circular(Radii.chip),
                      border: Border.all(color: p.rim),
                    ),
                    child: Text(
                      a.name,
                      style: MoneyText.base(
                        p,
                        size: 12.5,
                        w: FontWeight.w600,
                        color: p.ink,
                        height: 1.2,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
