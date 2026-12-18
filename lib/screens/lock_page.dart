import 'dart:async';

import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';

import '../data/applock.dart';
import 'lock_reset.dart';
import '../design/components.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';
import 'passcode.dart';

/// What the app shows instead of anything else while it is locked. It reveals
/// nothing about what is inside: no balances, no categories, not even which
/// mode the app was in.
///
/// The fingerprint comes first when he turned it on, with the passcode one tap
/// away underneath, so a refused finger is never a dead end. The passcode is
/// six dots and a number pad - the same two pieces the setup screen uses, in
/// the same places, so the gesture he learns once works everywhere.
class LockPage extends StatefulWidget {
  const LockPage({
    super.key,
    required this.lock,
    required this.palette,
    required this.strings,
  });

  final AppLock lock;
  final Palette palette;
  final MoneyStrings strings;

  @override
  State<LockPage> createState() => _LockPageState();
}

class _LockPageState extends State<LockPage> {
  final LocalAuthentication _auth = LocalAuthentication();

  String _code = '';
  String _error = '';
  int _shake = 0;
  bool _bioTried = false;

  /// The fingerprint is offered first when it is on; the pad is one tap behind
  /// it, and it is what he gets when it is off.
  bool _byCode = false;

  int _waitSeconds = 0;
  Timer? _ticker;

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _biometric() async {
    final MoneyStrings t = widget.strings;
    try {
      final bool can =
          await _auth.canCheckBiometrics || await _auth.isDeviceSupported();
      if (!can) {
        setState(() {
          _error = t.lockBioUnavailable;
          _byCode = true;
        });
        return;
      }
      final bool ok = await _auth.authenticate(
        localizedReason: t.lockBioReason,
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
      if (!mounted) return;
      if (ok) {
        widget.lock.markUnlocked();
      } else {
        setState(() {
          _error = t.lockBioFailed;
          _byCode = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = t.lockBioUnavailable;
          _byCode = true;
        });
      }
    }
  }

  void _digit(String d) {
    if (_waitSeconds > 0 || _code.length >= 6) return;
    setState(() {
      _code += d;
      if (_error.isNotEmpty) _error = '';
    });
    if (_code.length == 6) _check();
  }

  void _delete() {
    if (_code.isEmpty) return;
    setState(() => _code = _code.substring(0, _code.length - 1));
  }

  void _check() {
    if (widget.lock.verify(_code)) {
      widget.lock.rightTry();
      widget.lock.markUnlocked();
      return;
    }
    setState(() {
      _code = '';
      _shake++;
      _error = widget.strings.lockWrong;
    });
    // The count and the wait live on the phone, so reopening the app does not
    // hand him five fresh tries.
    widget.lock.wrongTry().then((int wait) {
      if (!mounted) return;
      if (wait > 0) {
        _startWait(wait);
      }
    });
  }

  void _startWait(int seconds) {
    _ticker?.cancel();
    setState(() {
      _waitSeconds = seconds;
      _error = widget.strings.lockLockout(seconds);
    });
    _ticker = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _waitSeconds--;
        if (_waitSeconds <= 0) {
          timer.cancel();
          _waitSeconds = 0;
          _error = '';
        } else {
          _error = widget.strings.lockLockout(_waitSeconds);
        }
      });
    });
  }

  @override
  void initState() {
    super.initState();
    // Review hooks, so both states can be captured without a working click:
    // ?lockauth=reset opens the reset sheet, ?lockwrong=1 enters six wrong
    // digits through the same handler the pad calls.
    final String asked = Uri.base.queryParameters['lockauth'] ?? '';
    if (widget.lock.on && (asked == 'reset' || asked == 'resetcode')) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          showPasswordReset(
            context,
            palette: widget.palette,
            strings: widget.strings,
            mode: ResetMode.passcode,
            lock: widget.lock,
            alreadySent: asked == 'resetcode',
          );
        }
      });
    }
    if (Uri.base.queryParameters['lockwrong'] == '1') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        for (final String d in '111111'.split('')) {
          _digit(d);
        }
      });
    }
    // A wait that was already running before the app closed carries on.
    final int waiting = widget.lock.waitSeconds;
    if (waiting > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _byCode = true;
          _startWait(waiting);
        }
      });
    }
    // The phone's own unlock first when he turned it on.
    _byCode = !widget.lock.bio && waiting == 0;
    if (widget.lock.bio && !_bioTried) {
      _bioTried = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _biometric();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = widget.palette;
    final MoneyStrings t = widget.strings;
    return Directionality(
      textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: CanvasBackground(
          spec: p.canvasSpec,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.page),
              child: Column(
                children: <Widget>[
                  const Spacer(),
                  const BrandMark(size: 50),
                  const SizedBox(height: 18),
                  Text(
                    t.lockTitle,
                    textAlign: TextAlign.center,
                    style: MoneyText.base(
                      p,
                      size: 22,
                      w: FontWeight.w700,
                      height: 1.2,
                      tracking: -0.01,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    t.lockBody,
                    textAlign: TextAlign.center,
                    style: MoneyText.base(
                      p,
                      size: 12.5,
                      color: p.ink3,
                      height: 1.45,
                      tracking: 0,
                    ),
                  ),
                  const SizedBox(height: 26),
                  // The dots sit just above the pad, where the thumb already is.
                  if (_byCode)
                    PasscodeEntry(
                      p: p,
                      t: t,
                      filled: _code.length,
                      onDigit: _digit,
                      onDelete: _delete,
                      note: _error.isNotEmpty ? _error : t.lockDigitsNote,
                      bad: _error.isNotEmpty,
                      shake: _shake,
                      enabled: _waitSeconds == 0,
                    )
                  else ...<Widget>[
                    PasscodeDots(p: p, filled: 0, dim: true),
                    const SizedBox(height: 18),
                    GestureDetector(
                      onTap: _biometric,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        width: 84,
                        height: 84,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: p.surface2,
                          border: Border.all(color: kAccent, width: 1.6),
                        ),
                        child: Icon(
                          Icons.fingerprint_rounded,
                          size: 38,
                          color: p.accentText,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      t.lockBioTap,
                      textAlign: TextAlign.center,
                      style: MoneyText.base(
                        p,
                        size: 12.5,
                        w: FontWeight.w600,
                        color: p.ink2,
                        height: 1.3,
                        tracking: 0,
                      ),
                    ),
                    const SizedBox(height: 4),
                    SizedBox(
                      height: 34,
                      child: Center(
                        child: Text(
                          _error,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          style: MoneyText.base(
                            p,
                            size: 11.5,
                            w: FontWeight.w600,
                            color: p.neg,
                            height: 1.25,
                            tracking: 0,
                          ),
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => setState(() {
                        _byCode = true;
                        _error = '';
                      }),
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: p.ring),
                        ),
                        child: Text(
                          t.lockUsePasscode,
                          style: MoneyText.base(
                            p,
                            size: 12.5,
                            w: FontWeight.w600,
                            color: p.ink2,
                            height: 1.2,
                            tracking: 0,
                          ),
                        ),
                      ),
                    ),
                  ],
                  // One spacer at the top only: the pad then sits low, where a
                  // thumb expects it, instead of floating in the middle.
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      if (_byCode && widget.lock.bio)
                        TextButton(
                          onPressed: () => setState(() {
                            _byCode = false;
                            _error = '';
                          }),
                          child: Text(
                            t.lockUseBio,
                            style: MoneyText.base(
                              p,
                              size: 13,
                              w: FontWeight.w600,
                              color: p.accentText,
                              height: 1.2,
                              tracking: 0,
                            ),
                          ),
                        ),
                      TextButton(
                        onPressed: () => _forgot(p, t),
                        child: Text(
                          t.lockForgot,
                          style: MoneyText.base(
                            p,
                            size: 13,
                            w: FontWeight.w600,
                            color: p.ink3,
                            height: 1.2,
                            tracking: 0,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// A forgotten passcode costs an emailed code, not his data: the code proves
  /// it is him, and then he chooses a new passcode.
  void _forgot(Palette p, MoneyStrings t) {
    showPasswordReset(
      context,
      palette: p,
      strings: t,
      mode: ResetMode.passcode,
      lock: widget.lock,
    );
  }
}
