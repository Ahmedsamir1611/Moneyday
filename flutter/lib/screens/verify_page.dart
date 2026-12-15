import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../data/verify.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';

/// Where the email badge is earned. The first-run flow will open this same
/// step; until that flow exists, the badge on Profile is the way back to it, so
/// nobody who skipped or failed it is stuck unverified with no route.
Future<void> showVerifyPage(BuildContext context, {required MoneyStore store}) {
  final MoneyScope scope = MoneyScope.of(context);
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (BuildContext ctx) => MoneyScope(
        palette: scope.palette,
        strings: scope.strings,
        rtl: scope.rtl,
        store: store,
        child: _VerifyPage(store: store),
      ),
    ),
  );
}

class _VerifyPage extends StatefulWidget {
  const _VerifyPage({required this.store});
  final MoneyStore store;

  @override
  State<_VerifyPage> createState() => _VerifyPageState();
}

class _VerifyPageState extends State<_VerifyPage> {
  static const EmailVerifier _verifier = UnreachableVerifier();

  final TextEditingController _email = TextEditingController();
  final TextEditingController _code = TextEditingController();
  VerifyState _state = VerifyState.none;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final Settings s = widget.store.data.settings;
    _email.text = s.email;
    _state = s.emailVerified ? VerifyState.verified : VerifyState.none;
  }

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _busy = true);
    final VerifyState r = await _verifier.requestCode(_email.text.trim());
    if (!mounted) return;
    setState(() {
      _busy = false;
      _state = r;
    });
  }

  Future<void> _confirm() async {
    setState(() => _busy = true);
    final VerifyState r = await _verifier.submitCode(_email.text.trim(), _code.text.trim());
    if (!mounted) return;
    setState(() {
      _busy = false;
      _state = r;
    });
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
                  Text(t.emailLabel, style: MoneyText.base(p, size: 16, w: FontWeight.w700, height: 1.2, tracking: -0.01)),
                ],
              ),
              const SizedBox(height: 20),
              if (verified)
                Row(
                  children: <Widget>[
                    Icon(Icons.verified_rounded, size: 18, color: p.pos),
                    const SizedBox(width: 8),
                    Expanded(child: Text(widget.store.data.settings.email, textDirection: TextDirection.ltr, style: MoneyText.base(p, size: 14, w: FontWeight.w600, height: 1.2, tracking: 0))),
                    Text(t.verifiedLabel, style: MoneyText.base(p, size: 12, w: FontWeight.w700, color: p.pos, height: 1.2, tracking: 0)),
                  ],
                )
              else ...<Widget>[
                Container(
                  height: 46,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(color: p.surface2, borderRadius: BorderRadius.circular(12), border: Border.all(color: p.ring)),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          textDirection: TextDirection.ltr,
                          textAlign: TextAlign.left,
                          style: MoneyText.base(p, size: 13.5, w: FontWeight.w600, height: 1.2, tracking: 0),
                          decoration: InputDecoration(
                            isCollapsed: true,
                            border: InputBorder.none,
                            hintText: t.emailHint,
                            hintStyle: MoneyText.base(p, size: 13, color: p.ink3, height: 1.2, tracking: 0),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                if (sent) ...<Widget>[
                  Text('${t.codeSentTo} ${_email.text.trim()}', textDirection: TextDirection.ltr, textAlign: t.ar ? TextAlign.right : TextAlign.left, style: MoneyText.base(p, size: 11.5, color: p.ink3, height: 1.3, tracking: 0)),
                  const SizedBox(height: 8),
                  Container(
                    height: 46,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(color: p.surface2, borderRadius: BorderRadius.circular(12), border: Border.all(color: p.ring)),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            controller: _code,
                            keyboardType: TextInputType.number,
                            textDirection: TextDirection.ltr,
                            style: MoneyText.base(p, size: 13.5, w: FontWeight.w600, height: 1.2, tracking: 0),
                            decoration: InputDecoration(
                              isCollapsed: true,
                              border: InputBorder.none,
                              hintText: t.codeLabel,
                              hintStyle: MoneyText.base(p, size: 13, color: p.ink3, height: 1.2, tracking: 0),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  _button(p, t.confirmCode, _confirm, solid: true),
                ] else
                  _button(p, t.sendCode, _send),
                if (_state == VerifyState.unreachable) ...<Widget>[
                  const SizedBox(height: 10),
                  Text(t.cannotReach, style: MoneyText.base(p, size: 11.5, color: p.neg, height: 1.35, tracking: 0)),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _button(Palette p, String label, VoidCallback onTap, {bool solid = false}) {
    return GestureDetector(
      onTap: _busy ? null : onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: solid ? kAccent : p.surface2,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: solid ? kAccent : p.ring),
        ),
        child: Text(label, style: MoneyText.base(p, size: 12.5, w: FontWeight.w700, color: solid ? Colors.white : p.ink2, height: 1.2, tracking: 0)),
      ),
    );
  }
}
