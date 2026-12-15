import 'package:flutter/material.dart';

import '../data/api.dart';
import '../data/store.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';

/// The gate. Nothing opens until the server answers with a token, and there is
/// no path where a failed sign-in still gets in.
Future<void> showSignInPage(BuildContext context, {required MoneyStore store}) {
  final MoneyScope scope = MoneyScope.of(context);
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (BuildContext ctx) => MoneyScope(
        palette: scope.palette,
        strings: scope.strings,
        rtl: scope.rtl,
        store: store,
        child: _SignInPage(store: store),
      ),
    ),
  );
}

class _SignInPage extends StatefulWidget {
  const _SignInPage({required this.store});
  final MoneyStore store;

  @override
  State<_SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<_SignInPage> {
  static const MoneyApiClient _api = MoneyApiClient();

  final TextEditingController _identity = TextEditingController();
  final TextEditingController _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _identity.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final SignInResult r = await _api.login(_identity.text.trim(), _password.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r.ok) {
        _error = null;
      } else if (r.unreachable) {
        _error = MoneyStrings(widget.store.uiLang).cannotReachServer;
      } else {
        _error = r.message;
      }
    });
    if (!r.ok) return;
    final MoneyStrings t = MoneyStrings(widget.store.uiLang);
    widget.store.accountToken = r.token!;
    widget.store.accountEmail = r.email ?? _identity.text.trim();
    widget.store.accountVerified = r.verified;
    // One read-only load straight after sign-in, so the app shows the
    // account's numbers rather than the demo ones the moment the sheet closes.
    final String? loadError = await widget.store.loadFromAccount();
    if (!mounted) return;
    widget.store.showToast(loadError ?? t.signedInToast);
    if (loadError == null) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final MoneyScope scope = MoneyScope.of(context);
    final Palette p = scope.palette;
    final MoneyStrings t = scope.strings;

    return Directionality(
      textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: CanvasBackground(
          spec: p.canvasSpec,
          child: ListView(
            padding: EdgeInsets.fromLTRB(Space.page, MediaQuery.of(context).padding.top + 40, Space.page, 28 + bottomInset(context)),
            children: <Widget>[
              Container(
                width: 54,
                height: 54,
                alignment: Alignment.center,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), gradient: LinearGradient(colors: <Color>[kAccent, kAccentSecond])),
                child: Text('M', style: MoneyText.base(p, size: 24, w: FontWeight.w700, color: Colors.white, height: 1.1, tracking: 0)),
              ),
              const SizedBox(height: 22),
              Text(t.signInTitle, style: MoneyText.base(p, size: 26, w: FontWeight.w700, height: 1.15, tracking: -0.02)),
              const SizedBox(height: 6),
              Text(t.signInBody, style: MoneyText.base(p, size: 13, color: p.ink3, height: 1.45, tracking: 0)),
              const SizedBox(height: 24),
              _field(p, t.emailLabel, _identity, false),
              const SizedBox(height: 12),
              _field(p, t.passwordLabel, _password, true),
              if (_error != null) ...<Widget>[
                const SizedBox(height: 12),
                Text(_error!, style: MoneyText.base(p, size: 12, color: p.neg, height: 1.4, tracking: 0)),
              ],
              const SizedBox(height: 18),
              GestureDetector(
                onTap: _busy ? null : _submit,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: kAccent, borderRadius: BorderRadius.circular(14)),
                  child: Text(_busy ? t.signInBusy : t.signInSubmit, style: MoneyText.base(p, size: 14, w: FontWeight.w700, color: Colors.white, height: 1.2, tracking: 0)),
                ),
              ),
              const SizedBox(height: 16),
              Text(t.signInNote, style: MoneyText.base(p, size: 11.5, color: p.ink3, height: 1.45, tracking: 0)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(Palette p, String label, TextEditingController c, bool secret) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label.toUpperCase(), style: MoneyText.label(p)),
        const SizedBox(height: 6),
        Container(
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: p.surface2, borderRadius: BorderRadius.circular(12), border: Border.all(color: p.ring)),
          child: Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: c,
                  obscureText: secret,
                  keyboardType: secret ? TextInputType.text : TextInputType.emailAddress,
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.left,
                  style: MoneyText.base(p, size: 14, w: FontWeight.w600, height: 1.2, tracking: 0),
                  decoration: const InputDecoration(isCollapsed: true, border: InputBorder.none),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
