import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../design/components.dart';
import '../design/motion.dart';

import '../data/api.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../data/verify.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';
import '../review.dart';

/// The step that earns the email badge, reached right after an account is made
/// and from the badge on Profile for anyone who skipped it.
///
/// It asks for one thing: the address on the account, then a code. There is no
/// phone field and no country picker on it, because nothing here is about a
/// phone number. When the server refuses, the screen shows the server's own
/// words, and it never reports verified without a confirmed answer.
Future<void> showVerifyPage(
  BuildContext context, {
  required MoneyStore store,
  EmailVerifier? verifier,
  bool gate = false,
}) {
  final MoneyScope scope = MoneyScope.of(context);
  return Navigator.of(context).push<void>(
    appPageRoute<void>(
      MoneyScope(
        palette: scope.palette,
        strings: scope.strings,
        rtl: scope.rtl,
        store: store,
        child: _VerifyPage(store: store, verifier: verifier, gate: gate),
      ),
    ),
  );
}

class _VerifyPage extends StatefulWidget {
  const _VerifyPage({required this.store, this.verifier, this.gate = false});
  final MoneyStore store;

  /// What asks for the code. Defaults to the server; a capture can hand in a
  /// stand-in so the code state can be looked at without sending mail.
  final EmailVerifier? verifier;

  /// True when this is the step right after signing up: there is an account
  /// behind it, so it offers "later" rather than trapping him here.
  final bool gate;

  @override
  State<_VerifyPage> createState() => _VerifyPageState();
}

class _VerifyPageState extends State<_VerifyPage> {
  late EmailVerifier _verifier = widget.verifier ?? const ApiVerifier();

  final TextEditingController _email = TextEditingController();
  final TextEditingController _code = TextEditingController();
  VerifyState _state = VerifyState.none;
  String _server = '';
  bool _busy = false;
  int _left = 0;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    final Settings s = widget.store.data.settings;
    _email.text = s.email;
    _state = s.emailVerified ? VerifyState.verified : VerifyState.none;
    if (reviewVerifyCode && _state == VerifyState.none) {
      // A capture-only stand-in: the code state drawn from a stub answer, so
      // no mail is sent and nothing claims the server said anything.
      _verifier = const _StubVerifier();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _send();
      });
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  void _countdown(int seconds) {
    _tick?.cancel();
    if (seconds <= 0) {
      setState(() => _left = 0);
      return;
    }
    setState(() => _left = seconds);
    _tick = Timer.periodic(const Duration(seconds: 1), (Timer t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _left = _left > 0 ? _left - 1 : 0);
      if (_left == 0) t.cancel();
    });
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _server = '';
    });
    final VerifyResult r = await _verifier.requestCode(_email.text.trim());
    if (!mounted) return;
    setState(() {
      _busy = false;
      _state = r.state;
      _server = r.message;
    });
    if (r.state == VerifyState.codeSent) _countdown(r.retryAfter);
  }

  Future<void> _confirm() async {
    setState(() {
      _busy = true;
      _server = '';
    });
    final VerifyResult r = await _verifier.submitCode(
      _email.text.trim(),
      _code.text.trim(),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _state = r.state;
      _server = r.message;
    });
    if (r.state == VerifyState.verified) {
      await widget.store.setEmailVerified(_email.text.trim());
      if (!mounted) return;
      widget.store.showToast(MoneyStrings(widget.store.uiLang).verifiedLabel);
      if (widget.gate && Navigator.of(context).canPop())
        Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final MoneyScope scope = MoneyScope.of(context);
    final Palette p = scope.palette;
    final MoneyStrings t = scope.strings;
    final bool verified = _state == VerifyState.verified;
    final bool sent = _state == VerifyState.codeSent;

    return Directionality(
      textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: CanvasBackground(
          spec: p.canvasSpec,
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              Space.page,
              math.max(MediaQuery.of(context).padding.top, 44),
              Space.page,
              28 + bottomInset(context),
            ),
            children: <Widget>[
              SizedBox(
                height: 44,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Transform.translate(
                    offset: const Offset(-11, 0),
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: GestureDetector(
                        onTap: () => Navigator.of(context).pop(),
                        behavior: HitTestBehavior.opaque,
                        child: Icon(
                          widget.gate
                              ? Icons.close_rounded
                              : Icons.arrow_back_rounded,
                          size: 22,
                          color: p.ink,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Center(child: BrandMark(size: 60)),
              const SizedBox(height: 32),
              Text(
                t.verifyTitle,
                style: MoneyText.base(
                  p,
                  size: 26,
                  w: FontWeight.w700,
                  height: 1.15,
                  tracking: -0.02,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                t.verifySub,
                style: MoneyText.base(
                  p,
                  size: 13,
                  color: p.ink3,
                  height: 1.45,
                  tracking: 0,
                ),
              ),
              const SizedBox(height: 28),
              Text(t.emailLabel.toUpperCase(), style: MoneyText.label(p)),
              const SizedBox(height: 6),
              if (verified)
                Container(
                  height: 56,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: p.surface2,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: p.ring),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(Icons.verified_rounded, size: 18, color: p.pos),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          widget.store.data.settings.email,
                          textDirection: TextDirection.ltr,
                          style: MoneyText.base(
                            p,
                            size: 14,
                            w: FontWeight.w600,
                            color: p.ink,
                            height: 1.2,
                            tracking: 0,
                          ),
                        ),
                      ),
                      Text(
                        t.verifiedLabel,
                        style: MoneyText.base(
                          p,
                          size: 12,
                          w: FontWeight.w700,
                          color: p.pos,
                          height: 1.2,
                          tracking: 0,
                        ),
                      ),
                    ],
                  ),
                )
              else ...<Widget>[
                // The address this account was made with. It is shown, not
                // typed again, so the step cannot verify a different one.
                Container(
                  height: 56,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: p.surface2,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: p.ring),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        Icons.alternate_email_rounded,
                        size: 17,
                        color: p.ink3,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _email.text.trim().isEmpty
                            ? TextField(
                                controller: _email,
                                keyboardType: TextInputType.emailAddress,
                                textDirection: TextDirection.ltr,
                                textAlign: TextAlign.left,
                                style: MoneyText.base(
                                  p,
                                  size: 14,
                                  w: FontWeight.w600,
                                  color: p.ink,
                                  height: 1.2,
                                  tracking: 0,
                                ),
                                decoration: InputDecoration(
                                  isCollapsed: true,
                                  border: InputBorder.none,
                                  hintText: t.emailHint,
                                  hintStyle: MoneyText.base(
                                    p,
                                    size: 13,
                                    color: p.ink3,
                                    height: 1.2,
                                    tracking: 0,
                                  ),
                                ),
                              )
                            : Text(
                                _email.text.trim(),
                                textDirection: TextDirection.ltr,
                                style: MoneyText.base(
                                  p,
                                  size: 14,
                                  w: FontWeight.w600,
                                  color: p.ink,
                                  height: 1.2,
                                  tracking: 0,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (sent) ...<Widget>[
                  Text(t.codeLabel.toUpperCase(), style: MoneyText.label(p)),
                  const SizedBox(height: 6),
                  Container(
                    height: 56,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: p.surface2,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: p.ring),
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            controller: _code,
                            keyboardType: TextInputType.number,
                            textDirection: TextDirection.ltr,
                            style: MoneyText.base(
                              p,
                              size: 18,
                              w: FontWeight.w700,
                              height: 1.2,
                              tracking: 2,
                            ),
                            decoration: InputDecoration(
                              isCollapsed: true,
                              border: InputBorder.none,
                              hintText: t.codeLabel,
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
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _button(p, t.confirmCode, _confirm, solid: true),
                  const SizedBox(height: 12),
                  Center(
                    child: _left > 0
                        ? Text(
                            t.resetResendIn(_left),
                            style: MoneyText.base(
                              p,
                              size: 11.5,
                              w: FontWeight.w500,
                              color: p.ink3,
                              height: 1.2,
                              tracking: 0,
                            ),
                          )
                        : GestureDetector(
                            onTap: _busy ? null : _send,
                            behavior: HitTestBehavior.opaque,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Text(
                                t.verifyResend,
                                style: MoneyText.link(p),
                              ),
                            ),
                          ),
                  ),
                ] else ...<Widget>[
                  const SizedBox(height: 14),
                  _button(p, t.sendCode, _send, solid: true),
                ],
                if (_state == VerifyState.refused &&
                    _server.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(Radii.control),
                      border: Border.all(color: p.neg),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          t.verifyRefusedTitle,
                          style: MoneyText.base(
                            p,
                            size: 11.5,
                            w: FontWeight.w700,
                            color: p.neg,
                            height: 1.2,
                            tracking: 0,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _server,
                          textDirection: TextDirection.ltr,
                          style: MoneyText.base(
                            p,
                            size: 11.5,
                            w: FontWeight.w500,
                            color: p.ink2,
                            height: 1.35,
                            tracking: 0,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (_state == VerifyState.unreachable) ...<Widget>[
                  const SizedBox(height: 12),
                  Text(
                    t.cannotReach,
                    style: MoneyText.base(
                      p,
                      size: 11.5,
                      w: FontWeight.w500,
                      color: p.neg,
                      height: 1.35,
                      tracking: 0,
                    ),
                  ),
                ],
                if (widget.gate) ...<Widget>[
                  const SizedBox(height: 14),
                  Center(
                    child: GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 0,
                          horizontal: 10,
                        ),
                        child: Text(
                          t.verifyLater,
                          style: MoneyText.base(
                            p,
                            size: 12.5,
                            w: FontWeight.w600,
                            color: p.ink3,
                            height: 1.2,
                            tracking: 0,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _button(
    Palette p,
    String label,
    VoidCallback onTap, {
    bool solid = false,
  }) {
    return GestureDetector(
      onTap: _busy ? null : onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: solid ? p.ink : p.surface2,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: solid ? p.ink : p.ring),
        ),
        child: Text(
          _busy ? '…' : label,
          style: MoneyText.base(
            p,
            size: 15,
            w: FontWeight.w600,
            color: solid ? p.canvas : p.ink2,
            height: 1.2,
            tracking: 0,
          ),
        ),
      ),
    );
  }
}

/// A stand-in that answers as if a code had been sent, used only to look at
/// the code state in a capture. It never reports a code as confirmed.
class _StubVerifier implements EmailVerifier {
  const _StubVerifier();

  @override
  Future<VerifyResult> requestCode(String address) async =>
      const VerifyResult(VerifyState.codeSent, retryAfter: 45);

  @override
  Future<VerifyResult> submitCode(String address, String code) async =>
      const VerifyResult(
        VerifyState.refused,
        message: 'stub: no code was checked',
      );

  @override
  Future<VerifyResult> status(String address) async =>
      const VerifyResult(VerifyState.none);
}
