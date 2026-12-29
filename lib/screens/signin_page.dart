import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemNavigator;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/api.dart';
import '../data/auth_supabase.dart';
import '../data/google_auth.dart';
import '../data/store.dart';
import '../design/components.dart';
import '../design/trial_bar.dart';
import '../design/motion.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';
import 'lock_reset.dart';
import 'verify_page.dart';
import '../design/login_artwork.dart';
import '../data/legal_text.dart';
import 'legal_page.dart';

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

  /// Where the last successful method is remembered on this phone.
  static const String lastMethodKey = 'moneyday.v2.lastMethod';

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final TextEditingController _identity = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final TextEditingController _username = TextEditingController();
  final TextEditingController _confirm = TextEditingController();

  /// landing, in, up. The landing is the method stack: Google and email, no
  /// tabs and no form. The email form is behind its own button.
  String _mode = 'landing';

  /// Which method he signed in with last time, on this phone: 'google', 'email'
  /// or empty. It decides the badge, and it is stored locally because it is
  /// about this device rather than about the account.
  String _lastMethod = '';

  /// Whether the password box is showing its text. The eye is the standard way
  /// to check what was typed, and without it a long password is typed blind.
  bool _showPassword = false;
  bool _showConfirm = false;
  bool _busy = false;
  String _error = '';
  String _info = '';

  /// Review hook: ?auth=up or ?auth=forgot opens that mode directly, so its
  /// layout can be looked at without driving a tap through the harness.
  @override
  void initState() {
    super.initState();
    // The username rule is shown under the field while it is being typed, so
    // the screen rebuilds on every keystroke in the sign-up form.
    _username.addListener(_onUsernameTyped);
    if (!widget.gate) {
      // Opened from inside the app, this page is the email form itself: there
      // is nothing to choose, he is already signed out of a screen that wants
      // his account back.
      _mode = 'in';
    }
    // The trial's own button asks for an account, so the gate opens on the
    // sign-up form rather than on the two ways in.
    if (widget.store.openSignupNext) {
      widget.store.openSignupNext = false;
      _mode = 'up';
    }
    _readLastMethod();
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

  /// The last method that actually signed him in. Read once, written on a
  /// success - never on a tap, so a cancelled Google sheet does not take the
  /// badge.
  Future<void> _readLastMethod() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String stored = prefs.getString(SignInPage.lastMethodKey) ?? '';
      if (!mounted || stored.isEmpty) return;
      setState(() => _lastMethod = stored);
    } catch (_) {
      // No preferences, no badge: it is a hint, not a fact the app needs.
    }
  }

  Future<void> _markUsed(String method) async {
    if (mounted) setState(() => _lastMethod = method);
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(SignInPage.lastMethodKey, method);
    } catch (_) {}
  }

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
      if (created.needsConfirm) {
        // The account exists; the project wants the address confirmed before
        // it hands out a session. This is not a failure and must never read as
        // one: it says what happened, what to do, and offers the mail again.
        setState(() => _busy = false);
        await _showConfirmSent(email);
        return;
      }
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

    // Validated before anything is asked of the server: an empty form used to
    // go out as a request and come back as "wrong email or password", which
    // blames him for a form that was never filled.
    if (!_emailOk(email)) {
      setState(() {
        _busy = false;
        _error = email.isEmpty ? t.authEmailNeeded : t.authEmailBad;
      });
      return;
    }
    if (_password.text.isEmpty) {
      setState(() {
        _busy = false;
        _error = t.authPwNeeded;
      });
      return;
    }
    final SignInResult r = await supabaseSignIn(email, _password.text);
    if (!mounted) return;
    if (!r.ok) {
      final String m = (r.message ?? '').toLowerCase();
      setState(() {
        _busy = false;
        // Three answers a person can act on keep their own words: a connection
        // that never reached the server, an address that still needs
        // confirming, and a rate limit. Everything else is the one line that
        // does not pretend to know which of the two was wrong.
        _error = r.unreachable || m == 'offline'
            ? t.authNet
            : m == 'unconfirmed'
            ? t.authUnconfirmed
            : m == 'limit' || m.contains('too many') || m.contains('429')
            ? t.authLim
            : t.authBad;
      });
      return;
    }
    await _afterToken(r);
  }

  /// The step after a signup that needs confirming: one screen, one sentence,
  /// and a way to ask for the mail again. It replaces the old code-entry page,
  /// which posted to endpoints this deployment does not have.
  Future<void> _showConfirmSent(String email) async {
    final MoneyStrings t = MoneyStrings(widget.store.uiLang);
    bool sending = false;
    String said = '';
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setLocal) => AlertDialog(
          backgroundColor: Palette.dark.sheet,
          title: Text(t.authCheckEmailTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(t.authCheckEmailBody(email)),
              if (said.isNotEmpty) ...<Widget>[
                const SizedBox(height: 10),
                Text(said, style: const TextStyle(fontSize: 12.5)),
              ],
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: sending
                  ? null
                  : () async {
                      setLocal(() {
                        sending = true;
                        said = '';
                      });
                      final String answer = await _resendConfirm(email);
                      if (!ctx.mounted) return;
                      setLocal(() {
                        sending = false;
                        said = answer;
                      });
                    },
              child: Text(t.authResend),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(t.authBackToSignIn),
            ),
          ],
        ),
      ),
    );
  }

  /// Ask the project for the same mail again. Its own words are shown, because
  /// a rate limit and a broken relay are different things to the person
  /// waiting.
  Future<String> _resendConfirm(String email) async {
    try {
      await Supabase.instance.client.auth.resend(
        type: OtpType.signup,
        email: email.trim(),
      );
      return MoneyStrings(widget.store.uiLang).authResent;
    } catch (e) {
      return MoneyStrings(widget.store.uiLang).authResendFailed;
    }
  }

  /// What happens once the server has given a token, whichever form produced
  /// it. The account is read before the app opens, so the seed is never on
  /// screen beside his numbers.
  Future<void> _afterToken(SignInResult r, {String method = 'email'}) async {
    await _markUsed(method);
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
    // The session the server just gave is written down before database mode
    // clears the token in memory: the order was the other way round, so what
    // was persisted was an empty string, and the next launch had no session to
    // restore and opened the shell on an empty account.
    await widget.store.rememberSession();
    final bool entered = await widget.store.enterDatabaseMode();
    if (!mounted) return;
    if (!entered) {
      // The server answered with a session and the app could not open the
      // account on it: he stays here with the reason rather than landing in an
      // account with nothing in it.
      setState(() {
        _busy = false;
        _error = t.accountLoadFailed;
      });
      return;
    }
    final String? loadError = await widget.store
        .connectAccount()
        .then((bool ok) => ok ? null : t.accountLoadFailed);
    if (!mounted) return;
    if (loadError != null) {
      setState(() {
        _busy = false;
        _error = '${t.accountLoadFailed}\n$loadError';
      });
      return;
    }
    // The trial's one question, asked while this screen is still on the screen
    // and the account is already loaded behind it: what was made in the trial
    // is either carried into the account now, or deleted. Both answers clear
    // the trial's own keys, so the question never comes back.
    final ({int entries, int accounts, int bills}) made =
        await widget.store.trialSummary();
    // The question is only for an account that was just created and holds
    // nothing: keeping a trial over a ledger that already has rows in it would
    // replace them. Signing in to an account with its own data deletes the
    // trial copy instead, and never merges the two.
    final bool freshAccount =
        widget.store.data.entries.isEmpty &&
        widget.store.data.accounts.isEmpty;
    if (!freshAccount) {
      if (made.entries > 0 || made.accounts > 0 || made.bills > 0) {
        await widget.store.discardTrialData();
      }
    } else if (made.entries > 0 || made.accounts > 0 || made.bills > 0) {
      if (!mounted) return;
      final bool keep = await showTrialKeepDialog(
        context,
        p: MoneyScope.of(context).palette,
        t: t,
        entries: made.entries,
        accounts: made.accounts,
        bills: made.bills,
      );
      if (keep) {
        await widget.store.keepTrialInAccount();
      } else {
        await widget.store.discardTrialData();
      }
    }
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
    if (_mode == 'landing') return _landing(context, p, t);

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
                    // No minimum on the narrow layout: a form taller than the
                    // window (Create account on a laptop) scrolls instead of
                    // pushing its button off the bottom.
                    minHeight: wide
                        ? math.max(0, cons.maxHeight - 64)
                        : 0,
                  ),
                  child: Align(
                    // On a phone the column starts under the status bar and
                    // grows down the page, which is what the design side's
                    // numbers measure from. On a window it stays centred.
                    alignment: wide
                        ? Alignment.center
                        : Alignment.topCenter,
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
                            // The back control's top is 44 from the screen, so
                            // the column starts under the status bar and the
                            // header row is the first thing on it.
                            wide
                                ? 0
                                : math.max(
                                    MediaQuery.of(context).padding.top,
                                    44,
                                  ),
                            0,
                            wide ? 0 : 28 + bottomInset(context),
                          ),
                          children: <Widget>[
              // The header the design side drew, in their numbers: the back
              // control keeps a 44 tap box whose 22 icon's left edge lands on
              // the page padding (44 box at 7, so the box is pulled 11 back
              // inside the 18 padding), and the brand sits centred under it.
              // The logo used to share the arrow's row and read as part of it.
              SizedBox(
                height: 44,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: widget.gate
                      ? Transform.translate(
                          offset: const Offset(-11, 0),
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: GestureDetector(
                              onTap: _busy
                                  ? null
                                  : () => setState(() {
                                        // One screen back, the way a web page
                                        // behaves: Create account returns to
                                        // Sign in, and Sign in to the landing.
                                        _mode = _mode == 'up'
                                            ? 'in'
                                            : 'landing';
                                        _error = '';
                                        _info = '';
                                      }),
                              behavior: HitTestBehavior.opaque,
                              child: Icon(
                                t.ar
                                    ? Icons.arrow_forward_rounded
                                    : Icons.arrow_back_rounded,
                                size: 22,
                                color: p.ink,
                              ),
                            ),
                          ),
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: Semantics(
                  image: true,
                  label: 'Moneyday',
                  child: BrandMark(size: 60),
                ),
              ),
              const SizedBox(height: 32),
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
              const SizedBox(height: 8),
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
              const SizedBox(height: 28),
              _field(p, t.emailLabel, _identity, false, enabled: !_busy),
              if (_mode == 'up') ...<Widget>[
                const SizedBox(height: 14),
                _field(
                  p,
                  t.authUserLabel,
                  _username,
                  false,
                  enabled: !_busy,
                  note: _usernameNote(t),
                ),
              ],
              const SizedBox(height: 14),
              _field(
                p,
                t.passwordLabel,
                _password,
                true,
                enabled: !_busy,
                revealed: _showPassword,
                onReveal: () => setState(() => _showPassword = !_showPassword),
              ),
              if (_mode == 'up') ...<Widget>[
                const SizedBox(height: 14),
                _field(
                  p,
                  t.authConfirm,
                  _confirm,
                  true,
                  enabled: !_busy,
                  revealed: _showConfirm,
                  onReveal: () => setState(() => _showConfirm = !_showConfirm),
                ),
              ],
              // The session that ended by itself says so here, in the place a
              // refusal would appear, before he types anything: a sign-in
              // screen with no explanation reads as the app having lost him.
              if (_error.isEmpty && widget.store.gateNotice == 'session') ...<Widget>[
                const SizedBox(height: 12),
                Text(
                  t.authSessionEnded,
                  style: MoneyText.base(
                    p,
                    size: 12,
                    color: p.ink3,
                    height: 1.4,
                    tracking: 0,
                  ),
                ),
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
              // Above the button, where the renders put it: the thing you do
              // when the password does not work is read before you press it.
              if (_mode == 'in') ...<Widget>[
                const SizedBox(height: 5),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: _link(t.authForgot, () async {
                    if (_busy) return;
                    final MoneyScope scope = MoneyScope.of(context);
                    await showPasswordReset(
                      context,
                      palette: scope.palette,
                      strings: scope.strings,
                      mode: ResetMode.password,
                    );
                  }, p),
                ),
              ],
              SizedBox(height: _mode == 'in' ? 14 : 20),
              GestureDetector(
                onTap: _busy ? null : _submit,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  height: 56,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    // The same primary as the rest of the app: the ink itself,
                    // with the label taken from the canvas. On dark that is a
                    // white button with black words, on light navy with white,
                    // and the accent is not on this screen at all.
                    color: p.ink,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: _busy
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  p.canvas,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              t.authWait,
                              style: MoneyText.base(
                                p,
                                size: 15,
                                w: FontWeight.w600,
                                color: p.canvas,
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
                            size: 15,
                            w: FontWeight.w600,
                            color: p.canvas,
                            height: 1.2,
                            tracking: 0,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 12),
              // One line under the button, the way the renders have it: the
              // other way in, and nothing else. The screen used to carry three
              // lines of reassurance here, which is the filler he asked to cut.
              Center(
                child: _mode == 'in'
                    ? _link(t.authNewHere, () {
                        if (!_busy) _switch('up');
                      }, p)
                    : _link(t.authHave, () {
                        if (!_busy) _switch('in');
                      }, p),
              ),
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
        final String? m = r.message;
        _error = m == 'cancelled'
            ? t.googleCancelled
            : m == 'googlekey'
                ? t.googleKeyNotRegistered
                : (m != null && m.startsWith('failed:'))
                    ? '${t.googleFailed} (${m.substring(7).trim()})'
                    : t.googleFailed;
      });
      return;
    }
    await _afterToken(r, method: 'google');
  }

  void _onUsernameTyped() {
    if (!mounted || _mode != 'up') return;
    setState(() {});
  }

  /// Said while the field is being typed in, not after the button is pressed:
  /// a space in a username is refused by the rule, and a person should learn
  /// that from the field rather than from a refusal at the end of a form.
  String _usernameNote(MoneyStrings t) {
    if (_mode != 'up') return '';
    final String typed = _username.text;
    if (typed.isEmpty) return '';
    if (RegExp(r'^[A-Za-z0-9._]{3,20}$').hasMatch(typed.trim())) return '';
    return t.authUserBad;
  }

  /// The first screen: the artwork, the brand, and the two ways in. No tabs, no
  /// form, no copy that is not one of those.
  /// Opens the app as a trial. The store writes its own document under its own
  /// prefix and the root rebuilds on the notification, so this screen does not
  /// navigate anywhere itself.
  Future<void> _startTrial() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = '';
      _info = '';
    });
    await widget.store.startTrial();
    if (!mounted) return;
    setState(() => _busy = false);
  }

  /// The trial entry: outlined, accent, with one line under it that says what
  /// the person is about to get. It is deliberately not a filled button: the
  /// two ways into an account stay the strongest things on the screen.
  Widget _trialEntry(Palette p, MoneyStrings t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Opacity(
          opacity: _busy ? 0.45 : 1,
          child: Semantics(
            button: true,
            label: t.trialEnter,
            child: GestureDetector(
              onTap: _busy ? null : _startTrial,
              behavior: HitTestBehavior.opaque,
              child: Container(
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: kAccent.withValues(alpha: 0.62)),
                ),
                child: Text(
                  t.trialEnter,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MoneyText.base(
                    p,
                    size: 14.5,
                    w: FontWeight.w600,
                    height: 1.2,
                    tracking: -0.01,
                    color: kAccent,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 9),
        Text(
          t.trialEnterNote,
          textAlign: TextAlign.center,
          maxLines: 2,
          style: MoneyText.base(
            p,
            size: 11,
            color: p.ink3,
            height: 1.35,
            tracking: 0,
          ),
        ),
      ],
    );
  }

  Widget _landing(BuildContext context, Palette p, MoneyStrings t) {
    return Directionality(
      textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: p.canvas,
        body: Stack(
          children: <Widget>[
            Positioned.fill(
              child: Semantics(
                image: true,
                label: t.heroArtLabel,
                child: LoginArtwork(),
              ),
            ),
            SafeArea(
              child: LayoutBuilder(
                builder: (BuildContext c, BoxConstraints cons) {
                  final bool wide = cons.maxWidth >= 900;
                  final double side = wide ? (cons.maxWidth - 440) / 2 : Space.page;
                  return Padding(
                    padding: EdgeInsets.symmetric(horizontal: side),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        SizedBox(height: wide ? 24 : 24),
                        // The brand, centred, with the tagline under it. The
                        // gaps here are a scale: 24 to the mark, 12 to the
                        // wordmark, 8 to the tagline, 24 to the artwork.
                        Center(
                          child: Semantics(
                            image: true,
                            label: 'Moneyday',
                            child: BrandMark(size: 64),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Center(
                          child: Text(
                            'Moneyday',
                            textAlign: TextAlign.center,
                            style: MoneyText.base(
                              p,
                              size: 28,
                              w: FontWeight.w700,
                              height: 1.1,
                              tracking: -0.028,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        // The screen's own line, not one written for this
                        // layout: the app already says this in both languages,
                        // and a second sentence saying the same thing in
                        // different words is invented copy.
                        Text(
                          t.authSignInSub,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          style: MoneyText.base(
                            p,
                            size: 12.5,
                            color: p.ink3,
                            height: 1.4,
                            tracking: 0,
                          ),
                        ),
                        // The artwork's own slot. It sits in the flow rather
                        // than behind the stack, so the methods can never land
                        // on it, and a gap is reserved under it - the largest
                        // gap on the screen is the one above the button stack.
                        // On a short screen the picture scales down instead of
                        // crowding the buttons.
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 24, bottom: 32),
                            child: Center(
                              // The slot belongs to the artwork. It used to be
                              // pinned to the top of a slot it never filled, so
                              // on a wide screen every spare point collected in
                              // one band between the picture and the buttons -
                              // about 220 of them at 1600x813, which is the
                              // empty space he refuses to have on a screen. It
                              // is centred and allowed to grow now, and a short
                              // phone still scales it down rather than crowding
                              // the methods.
                              child: FittedBox(
                                fit: BoxFit.contain,
                                child: SizedBox(
                                  width: LoginArtwork.artWidth,
                                  height: LoginArtwork.artHeight,
                                  child: Image.asset(
                                    p.canvas.computeLuminance() < 0.5
                                        ? LoginArtwork.darkAsset
                                        : LoginArtwork.lightAsset,
                                    fit: BoxFit.contain,
                                    filterQuality: FilterQuality.medium,
                                    errorBuilder: (
                                      BuildContext c,
                                      Object e,
                                      StackTrace? s,
                                    ) => const SizedBox.shrink(),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        // The methods, at the bottom, full width.
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            if (googleReady) ...<Widget>[
                              _methodButton(
                                p: p,
                                t: t,
                                label: t.googleContinue,
                                lastUsed: _lastMethod == 'google',
                                google: true,
                                onTap: _busy ? null : _google,
                              ),
                              const SizedBox(height: 12),
                            ],
                            _methodButton(
                              p: p,
                              t: t,
                              label: t.authContinueEmail,
                              lastUsed: _lastMethod == 'email',
                              google: false,
                              onTap: _busy
                                  ? null
                                  : () => setState(() {
                                        _mode = 'in';
                                        _error = '';
                                        _info = '';
                                      }),
                            ),
                            const SizedBox(height: 12),
                            // The trial: the third way in, and the quietest.
                            // The two account buttons stay the loud ones - a
                            // trial is not what the app is selling - but it is
                            // a real button rather than a link, because the
                            // person it is for has no account and nothing to
                            // lose by pressing it.
                            _trialEntry(p, t),
                            const SizedBox(height: 14),
                            // The terms line, with its two link words. Apple
                            // is not here and the divider that introduced it is
                            // not either: there is no iOS build, so a second
                            // method under a line saying "or continue with"
                            // would be a door onto nothing.
                            _termsLine(p, t),
                            SizedBox(height: wide ? 12 : 20),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The terms sentence with its two words tappable. One string, so the
  /// sentence translates as a sentence rather than as three fragments.
  Widget _termsLine(Palette p, MoneyStrings t) {
    final String full = t.authTermsLine;
    final String terms = t.authTermsWord;
    final String privacy = t.authPrivacyWord;
    final TextStyle quiet = MoneyText.base(
      p,
      size: 11,
      color: p.ink3,
      height: 1.4,
      tracking: 0,
    );
    final TextStyle linkStyle = quiet.copyWith(
      color: p.accentText,
      fontWeight: FontWeight.w600,
    );
    final List<InlineSpan> spans = <InlineSpan>[];
    int at = 0;
    void plain(String text) {
      if (text.isEmpty) return;
      spans.add(TextSpan(text: text, style: quiet));
    }

    void link(String word) {
      final int i = full.indexOf(word, at);
      if (i < 0) return;
      plain(full.substring(at, i));
      // A real link, not a coloured word: assistive tech is told it is a link,
      // and the target is 44 tall. The padding is invisible, so the sentence
      // still reads as one line.
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.baseline,
          baseline: TextBaseline.alphabetic,
          child: Semantics(
            link: true,
            label: word,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _legal(word),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text(word, style: linkStyle),
              ),
            ),
          ),
        ),
      );
      at = i + word.length;
    }

    final int termsAt = full.indexOf(terms);
    final int privacyAt = full.indexOf(privacy);
    if (termsAt < 0 && privacyAt < 0) {
      plain(full);
    } else if (privacyAt >= 0 && (termsAt < 0 || privacyAt < termsAt)) {
      link(privacy);
      link(terms);
    } else {
      link(terms);
      link(privacy);
    }
    plain(full.substring(at));
    return Padding(
      // The 44 tap targets add height above and below the words; this takes it
      // back out so the line sits where it always did.
      padding: const EdgeInsets.symmetric(vertical: -0.0),
      child: Text.rich(
        TextSpan(children: spans),
        textAlign: TextAlign.center,
      ),
    );
  }

  /// Each link opens its own page inside the app, with the text bundled so it
  /// opens with no connection. The body is a placeholder until the drafted text
  /// lands in legal_text.dart.
  void _legal(String word) {
    final MoneyStrings t = _t;
    final bool terms = word == t.authTermsWord;
    // On the web the page gets an address and a history entry of its own, so
    // the browser's Back button comes back here instead of leaving the app.
    if (kIsWeb) {
      SystemNavigator.routeInformationUpdated(
        uri: Uri.parse(terms ? '/legal/terms' : '/legal/privacy'),
        replace: false,
      );
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext c) => LegalPage(
          palette: MoneyScope.of(context).palette,
          strings: t,
          title: terms ? t.authTermsWord : t.authPrivacyWord,
          blocks: terms
              ? (t.ar ? kTermsAr : kTermsEn)
              : (t.ar ? kPrivacyAr : kPrivacyEn),
        ),
      ),
    ).then((_) {
      if (kIsWeb) {
        SystemNavigator.routeInformationUpdated(uri: Uri.parse('/'));
      }
    });
  }
  /// One method, full width, 56 high. Google carries its own coloured mark; the
  /// email button is the quieter one. The badge says which he used last, and it
  /// only ever appears on a method that actually signed him in.
  Widget _methodButton({
    required Palette p,
    required MoneyStrings t,
    required String label,
    required bool lastUsed,
    required bool google,
    required VoidCallback? onTap,
  }) {
    return Opacity(
      opacity: onTap == null ? 0.45 : 1,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          height: 56,
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            // The email pill is lifted off the field so it reads as something
            // to press: on true black the palette's own surface2 sat at 1.07:1
            // against the canvas, which is an outline, not a button. A 6% lift
            // of the ink keeps it quieter than the white Google pill and puts
            // it clearly above the field.
            color: google
                ? p.surface
                : Color.alphaBlend(p.ink.withValues(alpha: 0.06), p.surface2),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.ring),
          ),
          child: Row(
            children: <Widget>[
              if (google)
                Image.asset(
                  'assets/brand/g-logo.png',
                  width: 20,
                  height: 20,
                  filterQuality: FilterQuality.high,
                )
              else
                Icon(Icons.mail_outline_rounded, size: 20, color: p.ink2),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MoneyText.base(
                    p,
                    size: 15,
                    w: FontWeight.w600,
                    height: 1.2,
                    tracking: -0.011,
                  ),
                ),
              ),
              if (lastUsed) ...<Widget>[
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: p.surface2,
                    borderRadius: BorderRadius.circular(Radii.chip),
                    border: Border.all(color: p.ring),
                  ),
                  child: Text(
                    t.authLastUsed,
                    style: MoneyText.base(
                      p,
                      size: 10.5,
                      w: FontWeight.w700,
                      color: p.ink2,
                      height: 1.1,
                      tracking: 0,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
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
    bool? revealed,
    VoidCallback? onReveal,
    String note = '',
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label.toUpperCase(), style: MoneyText.label(p)),
        const SizedBox(height: 6),
        Container(
          height: 56,
          padding: EdgeInsetsDirectional.only(start: 16, end: secret ? 6 : 16),
          decoration: BoxDecoration(
            color: p.surface2,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.ring),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: c,
                  enabled: enabled,
                  obscureText: secret && !(revealed ?? false),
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
              if (secret)
                // A 44 box around an 18 glyph: the tap target is the box, so
                // the field's own text area is not what the finger finds first.
                Semantics(
                  button: true,
                  label: (revealed ?? false)
                      ? MoneyScope.of(context).strings.hidePassword
                      : MoneyScope.of(context).strings.showPassword,
                  child: GestureDetector(
                    onTap: onReveal,
                    behavior: HitTestBehavior.opaque,
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: Icon(
                        (revealed ?? false)
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_rounded,
                        size: 18,
                        color: p.ink3,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (note.isNotEmpty) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            note,
            style: MoneyText.base(
              p,
              size: 11.5,
              color: p.ink3,
              height: 1.3,
              tracking: 0,
            ),
          ),
        ],
      ],
    );
  }
}
