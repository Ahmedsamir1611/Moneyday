import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../data/api.dart';
import '../data/auth_supabase.dart';
import '../data/google_auth.dart';
import '../data/store.dart';
import '../design/components.dart';
import '../design/motion.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';
import 'lock_reset.dart';
import 'verify_page.dart';

/// Opens the account screen over whatever is on screen. Used from Settings once
/// the app is open; the app's opening screen uses [SignInPage] with `gate: true`.
Future<void> showSignInPage(BuildContext context, {required MoneyStore store}) {
  final MoneyScope scope = MoneyScope.of(context);
  return Navigator.of(context).push<void>(
    appPageRoute<void>(
      MoneyScope(
        palette: scope.palette,
        strings: scope.strings,
        rtl: scope.rtl,
        store: store,
        child: SignInPage(store: store, gate: false),
      ),
    ),
  );
}

/// The gate. Nothing opens until the server answers with a token, and there is
/// no path where a failed sign-in still gets in. Guest is the one way past it
/// without an account, and it is a choice he makes here, once.
///
/// Three things happen on this one screen, because they are the same form with
/// different fields: signing in, creating an account, and asking for a reset
/// link. The words are the web build's own, not a second phrasing of them.
class SignInPage extends StatefulWidget {
  const SignInPage({super.key, required this.store, this.gate = false});

  final MoneyStore store;

  /// True when this is the app's opening screen: there is nothing behind it, so
  /// it never pops, and it offers guest mode.
  final bool gate;

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final TextEditingController _identity = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final TextEditingController _username = TextEditingController();
  final TextEditingController _confirm = TextEditingController();

  String _mode = 'in'; // in, up
  bool _busy = false;
  String _error = '';
  String _info = '';

  /// Review hook: ?auth=up or ?auth=forgot opens that mode directly, so its
  /// layout can be looked at without driving a tap through the harness.
  @override
  void initState() {
    super.initState();
    if (!widget.gate) return;
    if ((Uri.base.queryParameters['auth'] ?? '') == 'up') _mode = 'up';
    // A Google sign-in on the web leaves Google, comes back to this page with
    // the session in the URL, and lands here because the store has none yet.
    // Adopting it is what turns the redirect into a signed-in app.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final bool adopted = await adoptWebOAuthSession(widget.store);
      if (adopted && mounted) await _openAccount();
    });
  }

  @override
  void dispose() {
    _identity.dispose();
    _password.dispose();
    _username.dispose();
    _confirm.dispose();
    super.dispose();
  }

  MoneyStrings get _t => MoneyStrings(widget.store.uiLang);

  void _switch(String mode) {
    setState(() {
      _mode = mode;
      _error = '';
      _info = '';
    });
  }

  bool _emailOk(String v) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v);

  Future<void> _submit() async {
    final MoneyStrings t = _t;
    final String email = _identity.text.trim();
    setState(() {
      _busy = true;
      _error = '';
      _info = '';
    });

    if (_mode == 'up') {
      final String username = _username.text.trim();
      final String password = _password.text;
      if (!_emailOk(email)) {
        setState(() {
          _busy = false;
          _error = t.authEmailBad;
        });
        return;
      }
      if (!RegExp(r'^[A-Za-z0-9._]{3,20}$').hasMatch(username)) {
        setState(() {
          _busy = false;
          _error = t.authUserBad;
        });
        return;
      }
      if (password.length < 8) {
        setState(() {
          _busy = false;
          _error = t.authPwShort;
        });
        return;
      }
      if (password != _confirm.text) {
        setState(() {
          _busy = false;
          _error = t.authPwDiff;
        });
        return;
      }
      // One path, and it is the account's own database. The client may still
      // be starting when he taps, so the call waits for it; with no client at
      // all the result is the network message, which is the truth.
      final SignInResult created = await supabaseSignUp(
        email,
        password,
        username: username,
      );
      if (!mounted) return;
      if (!created.ok) {
        setState(() {
          _busy = false;
          // The server's own words, except where it names the username, which
          // is the case he can actually fix.
          final String m = (created.message ?? '').toLowerCase();
          _error = created.unreachable
              ? t.authNet
              : (m.contains('user') ||
                    m.contains('taken') ||
                    m.contains('exists'))
              ? t.authNameTaken
              : (created.message ?? t.authBad);
        });
        return;
      }
      await _afterToken(created);
      // A new account starts unverified. The step that earns the badge comes
      // right after it, and it can be put off.
      if (!created.verified && mounted) {
        await showVerifyPage(context, store: widget.store, gate: true);
      }
      return;
    }

    final SignInResult r = await supabaseSignIn(email, _password.text);
    if (!mounted) return;
    if (!r.ok) {
      final String m = (r.message ?? '').toLowerCase();
      setState(() {
        _busy = false;
        _error = r.unreachable
            ? t.authNet
            : m.contains('too many') || m.contains('429')
            ? t.authLim
            : t.authBad;
      });
      return;
    }
    await _afterToken(r);
  }

  /// What happens once the server has given a token, whichever form produced
  /// it. The account is read before the app opens, so the seed is never on
  /// screen beside his numbers.
  Future<void> _afterToken(SignInResult r) async {
    widget.store.accountToken = r.token!;
    widget.store.accountEmail = r.email ?? _identity.text.trim();
    widget.store.accountVerified = r.verified;
    await _openAccount();
  }

  Future<void> _openAccount() async {
    setState(() {
      _busy = true;
      _error = '';
    });
    final MoneyStrings t = _t;
    // Guest mode is a trial: what he typed is offered once, in memory, and the
    // read below replaces the store. Nothing is copied anywhere unless he says
    // yes to that one question afterwards.
    // On the account's own database the document is not read at all: the
    // session puts the store in database mode and the engine brings the rows.
    final String? loadError = await widget.store
        .enterDatabaseMode()
        .then((_) => widget.store.connectAccount())
        .then((bool ok) => ok ? null : t.accountLoadFailed);
    if (!mounted) return;
    if (loadError != null) {
      setState(() {
        _busy = false;
        _error = '${t.accountLoadFailed}\n$loadError';
      });
      return;
    }
    await widget.store.rememberSession();
    await widget.store.enterAccount();
    if (!mounted) return;
    setState(() => _busy = false);
    widget.store.showToast(t.signedInToast);
    if (!widget.gate) Navigator.of(context).pop();
  }

  /// The token is already in memory after a failed load, so a retry does not ask
  /// for the password again.
  Future<void> _retryLoad() => _openAccount();

  @override
  Widget build(BuildContext context) {
    final MoneyScope scope = MoneyScope.of(context);
    final Palette p = scope.palette;
    final MoneyStrings t = scope.strings;

    final String title = _mode == 'up' ? t.authSignupTitle : t.authSignInTitle;
    final String sub = _mode == 'up' ? t.authSignupSub : t.authSignInSub;
    final String primary = _mode == 'up' ? t.authCreate : t.signInSubmit;

    return Directionality(
      textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        // The canvas behind the card is the page, not a panel around it: on a
        // short viewport the gradient has to reach every edge, and a
        // transparent scaffold showed the browser's white under it.
        backgroundColor: p.canvas,
        body: CanvasBackground(
          spec: p.canvasSpec,
          // On a window the form is a card in the middle of the page, not a
          // phone's column stretched across a desk: 440 points of reading
          // width, vertically centred, with the brand above it. On a phone it
          // is exactly the screen it always was.
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints cons) {
              final bool wide = cons.maxWidth >= 900;
              return SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: wide
                      ? math.max(Space.page, (cons.maxWidth - 440) / 2)
                      : Space.page,
                  vertical: wide ? 32 : 0,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: wide
                        ? math.max(0, cons.maxHeight - 64)
                        : cons.maxHeight,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Container(
                        decoration: wide
                            ? BoxDecoration(
                                color: p.surface,
                                borderRadius: BorderRadius.circular(Radii.card),
                                border: Border.all(color: p.rim),
                                boxShadow: <BoxShadow>[
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.35),
                                    blurRadius: 40,
                                    offset: const Offset(0, 18),
                                  ),
                                ],
                              )
                            : null,
                        padding: wide
                            ? const EdgeInsets.fromLTRB(24, 24, 24, 24)
                            : EdgeInsets.zero,
                        child: ListView(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(
                            0,
                            wide
                                ? 0
                                : MediaQuery.of(context).padding.top + 40,
                            0,
                            wide ? 0 : 28 + bottomInset(context),
                          ),
                          children: <Widget>[
              const Align(
                alignment: AlignmentDirectional.centerStart,
                child: BrandMark(size: 54),
              ),
              const SizedBox(height: 22),
              Text(
                title,
                style: MoneyText.base(
                  p,
                  size: 26,
                  w: FontWeight.w700,
                  height: 1.15,
                  tracking: -0.02,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                sub,
                style: MoneyText.base(
                  p,
                  size: 13,
                  color: p.ink3,
                  height: 1.45,
                  tracking: 0,
                ),
              ),
              const SizedBox(height: 24),
              _field(p, t.emailLabel, _identity, false, enabled: !_busy),
              if (_mode == 'up') ...<Widget>[
                const SizedBox(height: 12),
                _field(p, t.authUserLabel, _username, false, enabled: !_busy),
              ],
              const SizedBox(height: 12),
              _field(p, t.passwordLabel, _password, true, enabled: !_busy),
              if (_mode == 'up') ...<Widget>[
                const SizedBox(height: 12),
                _field(p, t.authConfirm, _confirm, true, enabled: !_busy),
              ],
              if (_error.isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                Text(
                  _error,
                  style: MoneyText.base(
                    p,
                    size: 12,
                    color: p.neg,
                    height: 1.4,
                    tracking: 0,
                  ),
                ),
                if (widget.store.accountToken.isNotEmpty &&
                    _mode == 'in') ...<Widget>[
                  const SizedBox(height: 10),
                  GestureDetector(
                    onTap: _busy ? null : _retryLoad,
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: p.ring),
                      ),
                      child: Text(
                        t.tryAgain,
                        style: MoneyText.base(
                          p,
                          size: 13,
                          w: FontWeight.w600,
                          height: 1.2,
                          tracking: 0,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
              if (_info.isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                Text(
                  _info,
                  style: MoneyText.base(
                    p,
                    size: 12,
                    color: p.pos,
                    height: 1.4,
                    tracking: 0,
                  ),
                ),
              ],
              const SizedBox(height: 18),
              GestureDetector(
                onTap: _busy ? null : _submit,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: kAccent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: _busy
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              t.authWait,
                              style: MoneyText.base(
                                p,
                                size: 14,
                                w: FontWeight.w700,
                                color: Colors.white,
                                height: 1.2,
                                tracking: 0,
                              ),
                            ),
                          ],
                        )
                      : Text(
                          primary,
                          style: MoneyText.base(
                            p,
                            size: 14,
                            w: FontWeight.w700,
                            color: Colors.white,
                            height: 1.2,
                            tracking: 0,
                          ),
                        ),
                ),
              ),
              // Google, when this build has a client for it. It is not shown
              // otherwise: a button that cannot work is worse than no button.
              if (googleReady) ...<Widget>[
                const SizedBox(height: 10),
                Opacity(
                  opacity: _busy ? 0.45 : 1,
                  child: GestureDetector(
                    onTap: _busy ? null : _google,
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: p.ring),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          // Google's own mark, bundled as its own asset rather
                          // than drawn: the four colours and the shape are the
                          // brand, and an approximation of it is not it.
                          Image.asset(
                            'assets/brand/g-logo.png',
                            width: 18,
                            height: 18,
                            filterQuality: FilterQuality.high,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            t.googleContinue,
                            style: MoneyText.base(
                              p,
                              size: 14,
                              w: FontWeight.w600,
                              height: 1.2,
                              tracking: 0,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              // The gate offers a way in without an account, which the screen
              // documented and did not have: the app works on the phone, and
              // the account is what makes it travel.
              if (widget.gate) ...<Widget>[
                _link(t.continueGuest, () {
                  if (!_busy) _enterGuest();
                }, p),
                const SizedBox(height: 6),
              ],
              if (_mode == 'in') ...<Widget>[
                Text(
                  t.signInNote,
                  style: MoneyText.base(
                    p,
                    size: 11.5,
                    color: p.ink3,
                    height: 1.45,
                    tracking: 0,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 16,
                  runSpacing: 6,
                  children: <Widget>[
                    _link(t.authNewHere, () {
                      if (!_busy) _switch('up');
                    }, p),
                    _link(t.authForgot, () async {
                      if (_busy) return;
                      final MoneyScope scope = MoneyScope.of(context);
                      await showPasswordReset(
                        context,
                        palette: scope.palette,
                        strings: scope.strings,
                        mode: ResetMode.password,
                      );
                    }, p),
                  ],
                ),
              ] else
                _link(t.authHave, () {
                  if (!_busy) _switch('in');
                }, p),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  /// Google: the browser does the consent, the session comes back on the
  /// redirect, and what happens next is the same as any other way in.
  Future<void> _google() async {
    setState(() {
      _busy = true;
      _error = '';
    });
    final MoneyStrings t = _t;
    final SignInResult r = await supabaseSignInWithGoogle();
    if (!mounted) return;
    // The browser is already on its way to Google: no spinner to stop and no
    // error to draw, because nothing has failed and the page is leaving.
    if (r.message == kRedirecting) return;
    if (!r.ok) {
      setState(() {
        _busy = false;
        _error = r.message == 'cancelled' ? t.googleCancelled : t.googleFailed;
      });
      return;
    }
    await _afterToken(r);
  }

  /// Guest: the app opens with what is on this phone and nothing on an account.
  /// The session is remembered so the gate does not come back on every launch.
  Future<void> _enterGuest() async {
    await widget.store.enterGuest();
  }

  Widget _link(String label, VoidCallback onTap, Palette p) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(
          label,
          style: MoneyText.base(
            p,
            size: 12.5,
            w: FontWeight.w600,
            color: p.accentText,
            height: 1.3,
            tracking: 0,
          ),
        ),
      ),
    );
  }

  Widget _field(
    Palette p,
    String label,
    TextEditingController c,
    bool secret, {
    bool enabled = true,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label.toUpperCase(), style: MoneyText.label(p)),
        const SizedBox(height: 6),
        Container(
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: p.surface2,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: p.ring),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: c,
                  enabled: enabled,
                  obscureText: secret,
                  keyboardType: secret
                      ? TextInputType.text
                      : TextInputType.emailAddress,
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.left,
                  style: MoneyText.base(
                    p,
                    size: 14,
                    w: FontWeight.w600,
                    height: 1.2,
                    tracking: 0,
                  ),
                  decoration: const InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
