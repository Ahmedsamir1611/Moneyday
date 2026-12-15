import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';

import '../data/applock.dart';
import 'lock_reset.dart';
import '../design/components.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';

/// What the app shows instead of anything else while it is locked. It reveals
/// nothing about what is inside: no balances, no categories, not even which
/// mode the app was in.
class LockPage extends StatefulWidget {
  const LockPage({super.key, required this.lock, required this.palette, required this.strings});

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
  bool _bioTried = false;

  Future<void> _biometric() async {
    final MoneyStrings t = widget.strings;
    try {
      final bool can = await _auth.canCheckBiometrics || await _auth.isDeviceSupported();
      if (!can) {
        setState(() => _error = t.lockBioUnavailable);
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
        setState(() => _error = t.lockBioFailed);
      }
    } catch (_) {
      if (mounted) setState(() => _error = t.lockBioUnavailable);
    }
  }

  void _tap(String d) {
    if (_code.length >= 6) return;
    setState(() {
      _code += d;
      _error = '';
    });
    if (_code.length == 6) _check();
  }

  void _back() {
    if (_code.isEmpty) return;
    setState(() => _code = _code.substring(0, _code.length - 1));
  }

  void _check() {
    if (widget.lock.verify(_code)) {
      widget.lock.markUnlocked();
      return;
    }
    setState(() {
      _error = widget.strings.lockWrong;
      _code = '';
    });
  }

  @override
  void initState() {
    super.initState();
    // Review hook: ?lock=1&lockauth=reset (or resetcode) opens the reset sheet
    // so both steps can be looked at without driving taps.
    final String asked = Uri.base.queryParameters['lockauth'] ?? '';
    if (widget.lock.on && (asked == 'reset' || asked == 'resetcode')) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          showPasswordReset(context, palette: widget.palette, strings: widget.strings, mode: ResetMode.passcode, lock: widget.lock, alreadySent: asked == 'resetcode');
        }
      });
    }
    // Offer the phone's own unlock first when he turned it on; the passcode is
    // always there underneath, so a refused fingerprint is never a dead end.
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
                  const BrandMark(size: 54),
                  const SizedBox(height: 22),
                  Text(t.lockTitle, textAlign: TextAlign.center, style: MoneyText.base(p, size: 22, w: FontWeight.w700, height: 1.2, tracking: -0.01)),
                  const SizedBox(height: 8),
                  Text(t.lockBody, textAlign: TextAlign.center, style: MoneyText.base(p, size: 12.5, color: p.ink3, height: 1.45, tracking: 0)),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      for (int i = 0; i < 6; i++)
                        Container(
                          width: 12,
                          height: 12,
                          margin: const EdgeInsets.symmetric(horizontal: 6),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i < _code.length ? kAccent : p.surface2,
                            border: Border.all(color: i < _code.length ? kAccent : p.ink3, width: 1.6),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 18,
                    child: Text(_error, style: MoneyText.base(p, size: 11.5, color: p.neg, height: 1.2, tracking: 0)),
                  ),
                  const Spacer(),
                  _pad(p),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      if (widget.lock.bio)
                        TextButton(
                          onPressed: _biometric,
                          child: Text(t.lockUseBio, style: MoneyText.base(p, size: 13, w: FontWeight.w600, color: p.accentText, height: 1.2, tracking: 0)),
                        )
                      else
                        const SizedBox.shrink(),
                      TextButton(
                        onPressed: () => _forgot(p, t),
                        child: Text(t.lockForgot, style: MoneyText.base(p, size: 13, w: FontWeight.w600, color: p.ink3, height: 1.2, tracking: 0)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pad(Palette p) {
    Widget key(String label, {VoidCallback? onTap, IconData? icon}) {
      return GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          width: 72,
          height: 58,
          alignment: Alignment.center,
          margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: p.surface2),
          child: icon != null
              ? Icon(icon, size: 20, color: p.ink2)
              : Text(label, style: MoneyText.base(p, size: 22, w: FontWeight.w600, height: 1.1, tracking: 0)),
        ),
      );
    }

    return Column(
      children: <Widget>[
        for (final List<String> row in <List<String>>[
          <String>['1', '2', '3'],
          <String>['4', '5', '6'],
          <String>['7', '8', '9'],
        ])
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[for (final String d in row) key(d, onTap: () => _tap(d))],
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            key('', onTap: _check, icon: Icons.check_rounded),
            key('0', onTap: () => _tap('0')),
            key('', onTap: _back, icon: Icons.backspace_outlined),
          ],
        ),
      ],
    );
  }

  /// A forgotten passcode costs an emailed code, not his data: the code proves
  /// it is him, and then he chooses a new passcode.
  void _forgot(Palette p, MoneyStrings t) {
    showPasswordReset(context, palette: p, strings: t, mode: ResetMode.passcode, lock: widget.lock);
  }
}
