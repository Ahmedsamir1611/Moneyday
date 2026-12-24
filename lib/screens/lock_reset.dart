import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../data/api.dart';
import '../data/auth_supabase.dart';
import '../data/applock.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';
import 'lock_setup.dart';

/// There are two resets and they are one flow: the account password, and the
/// app passcode. Both mail a code to the address on the account, both take the
/// code, and they differ only in what the last step does with the proof.
enum ResetMode { passcode, password }

/// The reset, reached from the lock screen when he cannot get in, and from the
/// sign-in screen for the account password. One set of screens, one set of
/// words for the code part, and a different last step.
Future<void> showPasswordReset(
  BuildContext context, {
  required Palette palette,
  required MoneyStrings strings,
  required ResetMode mode,
  AppLock? lock,
  bool alreadySent = false,
}) {
  return showModalBottomSheet<void>(
    useSafeArea: true,
    context: context,
    isScrollControlled: true,
    // A sheet is a sheet on a desk too: it keeps a reading width and
    // sits in the middle of the window instead of running edge to edge.
    constraints: const BoxConstraints(maxWidth: 560),
    backgroundColor: Colors.transparent,
    isDismissible: true,
    enableDrag: true,
    builder: (BuildContext c) => _ResetSheet(
      palette: palette,
      strings: strings,
      mode: mode,
      lock: lock,
      alreadySent: alreadySent,
    ),
  );
}

class _ResetSheet extends StatefulWidget {
  const _ResetSheet({
    required this.palette,
    required this.strings,
    required this.mode,
    this.lock,
    this.alreadySent = false,
  });
  final Palette palette;
  final MoneyStrings strings;
  final ResetMode mode;
  final AppLock? lock;
  final bool alreadySent;

  @override
  State<_ResetSheet> createState() => _ResetSheetState();
}

class _ResetSheetState extends State<_ResetSheet> {
  static const MoneyApiClient _api = MoneyApiClient();

  final TextEditingController _email = TextEditingController();
  final TextEditingController _code = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final TextEditingController _confirm = TextEditingController();

  bool _sent = false;

  /// True when the mail that went out carries a link rather than a code. That
  /// is the browser's reset: Supabase mails the link, and there is no code for
  /// the app to check, so the sheet says where the link went and stops.
  bool _linkSent = false;
  bool _proved = false;
  bool _done = false;
  bool _busy = false;
  String _error = '';
  String? _token;

  /// When the code dies, and when another one may be asked for.
  DateTime? _codeDies;
  DateTime? _resendAt;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    if (widget.alreadySent) {
      _sent = true;
      // Review hook only: a sample address, so the "which inbox" line can be
      // seen without sending anything.
      _email.text = 'you@example.com';
      _codeDies = DateTime.now().add(const Duration(minutes: 8, seconds: 12));
      _resendAt = DateTime.now().add(const Duration(seconds: 45));
    }
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  MoneyStrings get t => widget.strings;
  bool get _isPassword => widget.mode == ResetMode.password;

  Future<void> _send() async {
    final String address = _email.text.trim();
    // Nothing goes to the server until the field holds an address.
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(address)) {
      setState(() => _error = t.resetBadEmail);
      return;
    }
    setState(() {
      _busy = true;
      _error = '';
    });
    // In a browser the account reset is Supabase's own: it mails the link from
    // the same origin the app is served from, so there is no cross-origin call
    // to be refused. The phone keeps the code flow it has always had.
    if (kIsWeb && _isPassword) {
      final SignInResult r = await supabaseReset(address);
      if (!mounted) return;
      setState(() {
        _busy = false;
        if (r.ok) {
          _sent = true;
          _linkSent = true;
        } else {
          // The server's own words when it has any, and the connection message
          // only when the connection really is what failed.
          _error = r.unreachable ? t.resetNet : (r.message ?? t.resetMailFail);
        }
      });
      return;
    }
    final ResetStart r = await _api.resetStart(address);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r.unreachable) {
        _error = t.resetNet;
      } else if (!r.ok) {
        _error = r.message ?? t.resetNet;
      } else {
        _sent = true;
        _resendAt = DateTime.now().add(Duration(seconds: r.retryAfter));
        _codeDies = DateTime.now().add(Duration(seconds: r.expiresIn));
      }
    });
  }

  Future<void> _check() async {
    final String code = _code.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() => _error = t.resetBadFormat);
      return;
    }
    setState(() {
      _busy = true;
      _error = '';
    });
    final ResetCheck r = await _api.resetCheck(_email.text.trim(), code);
    if (!mounted) return;
    if (r.ok) {
      setState(() {
        _busy = false;
        _proved = true;
        _token = r.token;
        _error = '';
      });
      // The passcode reset ends here: the token proves it is him, and the new
      // passcode is a device matter, so nothing about his account changes.
      if (!_isPassword) await _setNewPasscode();
      return;
    }
    setState(() {
      _busy = false;
      if (r.unreachable) {
        _error = t.resetNet;
        return;
      }
      switch (r.code) {
        case 'wrong_code':
          _error = t.resetWrong(r.attemptsLeft);
          break;
        case 'expired':
          _error = t.resetExpired;
          break;
        case 'throttled':
          _error = t.resetThrottled(r.retryAfter);
          break;
        case 'locked':
          _error = t.resetLocked(r.retryAfter);
          break;
        case 'bad_format':
          _error = t.resetBadFormat;
          break;
        case 'send_failed':
          _error = t.resetMailFail;
          break;
        default:
          _error = r.message ?? t.resetNet;
      }
    });
  }

  Future<void> _setNewPasscode() async {
    final AppLock? lock = widget.lock;
    if (lock == null) return;
    await lock.disable();
    if (!mounted) return;
    final NavigatorState nav = Navigator.of(context);
    nav.pop();
    await showLockSetup(context, palette: widget.palette, strings: t);
  }

  Future<void> _savePassword() async {
    final String password = _password.text;
    if (password.length < 8) {
      setState(() => _error = t.authPwShort);
      return;
    }
    if (password != _confirm.text) {
      setState(() => _error = t.authPwDiff);
      return;
    }
    setState(() {
      _busy = true;
      _error = '';
    });
    final String? failure = await _api.resetPassword(_token ?? '', password);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (failure == null) {
        _done = true;
      } else {
        _error = failure == 'unreachable' ? t.resetNet : t.resetPwFailed;
      }
    });
  }

  /// Seconds left, or zero. The words are the strings' job, because Arabic
  /// counts its own numbers rather than taking a Latin clock.
  int _left(DateTime? until) {
    if (until == null) return 0;
    final int s = until.difference(DateTime.now()).inSeconds;
    return s <= 0 ? 0 : s;
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = widget.palette;
    if (_linkSent) return _linkSentSheet(p);
    final int codeLeft = _left(_codeDies);
    final int resendLeft = _left(_resendAt);
    final bool canResend = resendLeft == 0;

    // The title names the step he is on, not the one after it: on this flow he
    // is already locked out, and a screen that says "set a passcode" while
    // asking for a code is the kind of thing that costs him another minute.
    final String title = _done
        ? t.resetPwDoneTitle
        : _proved && _isPassword
        ? t.resetPwTitle
        : _sent
        ? t.resetCodeTitle
        : (_isPassword ? t.resetPwStart : t.resetPasscodeStart);
    final String body = _done
        ? t.resetPwDone
        : _proved && _isPassword
        ? t.resetPwIntro
        : _sent
        ? t.resetSentWhere
        : (_isPassword
              ? (kIsWeb ? t.resetPwIntroWeb : t.resetPwIntro)
              : t.resetIntro);

    return Directionality(
      textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Container(
          padding: EdgeInsets.fromLTRB(
            Space.page,
            18,
            Space.page,
            20 + bottomInset(context),
          ),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            border: Border.all(color: p.ring),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: MoneyText.base(
                  p,
                  size: 18,
                  w: FontWeight.w700,
                  height: 1.2,
                  tracking: -0.01,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                body,
                style: MoneyText.base(
                  p,
                  size: 12,
                  color: p.ink3,
                  height: 1.45,
                  tracking: 0,
                ),
              ),
              const SizedBox(height: 16),
              if (_done) ...<Widget>[
                Text(
                  t.resetPwDoneBody,
                  style: MoneyText.base(
                    p,
                    size: 12,
                    color: p.pos,
                    height: 1.4,
                    tracking: 0,
                  ),
                ),
                const SizedBox(height: 14),
                _button(p, t.closeLabel, () => Navigator.of(context).pop()),
              ] else if (_proved && _isPassword) ...<Widget>[
                _field(p, t.resetPwLabel, _password, false, false),
                const SizedBox(height: 12),
                _field(p, t.resetPwConfirm, _confirm, false, false),
              ] else if (!_sent) ...<Widget>[
                _field(p, t.resetEmailLabel, _email, false, false),
              ] else ...<Widget>[
                _field(p, t.resetCodeLabel, _code, true, true),
                if (_masked(_email.text.trim()).isNotEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    t.resetSentTo(_masked(_email.text.trim())),
                    style: MoneyText.base(
                      p,
                      size: 11.5,
                      color: p.ink2,
                      height: 1.35,
                      tracking: 0,
                    ),
                  ),
                ],
                if (codeLeft > 0) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    t.resetCodeLeft(codeLeft),
                    style: MoneyText.base(
                      p,
                      size: 11.5,
                      color: p.ink3,
                      height: 1.3,
                      tracking: 0,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                // A disabled action, not a heading: muted and light while the
                // countdown runs, a real link the moment it ends.
                GestureDetector(
                  onTap: canResend && !_busy ? _send : null,
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      canResend ? t.resetResend : t.resetResendIn(resendLeft),
                      style: MoneyText.base(
                        p,
                        size: 12,
                        w: canResend ? FontWeight.w600 : FontWeight.w500,
                        color: canResend ? p.accentText : p.ink3,
                        height: 1.3,
                        tracking: 0,
                      ),
                    ),
                  ),
                ),
                Text(
                  t.resetNothingYet,
                  style: MoneyText.base(
                    p,
                    size: 11,
                    color: p.ink3,
                    height: 1.4,
                    tracking: 0,
                  ),
                ),
              ],
              if (_error.isNotEmpty) ...<Widget>[
                const SizedBox(height: 10),
                Text(
                  _error,
                  style: MoneyText.base(
                    p,
                    size: 11.5,
                    color: p.neg,
                    height: 1.35,
                    tracking: 0,
                  ),
                ),
              ],
              if (!_done) ...<Widget>[
                const SizedBox(height: 16),
                _button(
                  p,
                  _busy
                      ? t.authWait
                      : _proved && _isPassword
                      ? t.resetPwSave
                      : _sent
                      ? t.resetCheck
                      : (kIsWeb && _isPassword
                            ? t.resetSendLink
                            : t.resetSend),
                  _busy
                      ? null
                      : _proved && _isPassword
                      ? _savePassword
                      : _sent
                      ? _check
                      : _send,
                ),
                const SizedBox(height: 8),
                // The way back to the keypad, for anyone who opened this by
                // accident on a phone they cannot get into.
                _quietButton(
                  p,
                  _isPassword && kIsWeb ? t.resetClose : t.resetBack,
                  () => Navigator.of(context).pop(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// a•••@gmail.com: enough to know which inbox, not enough to read out.
  String _masked(String email) {
    final int at = email.indexOf('@');
    if (at <= 0) return email;
    final String name = email.substring(0, at);
    final String domain = email.substring(at);
    if (name.length <= 2) return '${name.characters.first}•••$domain';
    return '${name.substring(0, 2)}•••$domain';
  }

  Widget _quietButton(Palette p, String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 46,
        width: double.infinity,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.ring),
        ),
        child: Text(
          label,
          style: MoneyText.base(
            p,
            size: 13,
            w: FontWeight.w600,
            color: p.ink2,
            height: 1.2,
            tracking: 0,
          ),
        ),
      ),
    );
  }

  /// The browser's reset, after the mail has gone: the link is the whole
  /// instruction, so there is nothing to type and one way out.
  Widget _linkSentSheet(Palette p) {
    return Directionality(
      textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
      child: Container(
        padding: const EdgeInsets.fromLTRB(Space.page, 18, Space.page, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              t.resetLinkTitle,
              style: MoneyText.base(
                p,
                size: 18,
                w: FontWeight.w700,
                height: 1.2,
                tracking: -0.01,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              t.resetLinkBody(_email.text.trim()),
              style: MoneyText.base(
                p,
                size: 13,
                color: p.ink2,
                height: 1.5,
                tracking: 0,
              ),
            ),
            const SizedBox(height: 16),
            _button(p, t.resetClose, () => Navigator.of(context).pop()),
          ],
        ),
      ),
    );
  }

  Widget _button(Palette p, String label, VoidCallback? onTap) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 50,
        width: double.infinity,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: onTap == null ? p.surface2 : kAccent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          label,
          style: MoneyText.base(
            p,
            size: 14,
            w: FontWeight.w700,
            color: onTap == null ? p.ink3 : Colors.white,
            height: 1.2,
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
    bool numeric,
    bool spaced,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label.toUpperCase(), style: MoneyText.label(p)),
        const SizedBox(height: 6),
        // The visible label above is a plain text; the field itself is what a
        // screen reader lands on, so it carries the same name.
        Semantics(
          textField: true,
          label: label,
          child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: p.surface2,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: p.ring),
          ),
          child: Center(
            child: TextField(
              controller: c,
              obscureText:
                  !numeric &&
                  (label == t.resetPwLabel ||
                      label == t.resetPwConfirm ||
                      label == t.passwordLabel),
              keyboardType: numeric
                  ? TextInputType.number
                  : TextInputType.emailAddress,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.left,
              style: MoneyText.base(
                p,
                size: numeric ? 18 : 14,
                w: FontWeight.w600,
                height: 1.2,
                tracking: spaced ? 6 : 0,
              ),
              decoration: const InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                counterText: '',
              ),
            ),
          ),
        ),
        ),
      ],
    );
  }
}
