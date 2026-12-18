import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';

/// The two pieces every passcode screen shares: six dots and a number pad.
///
/// A passcode is never typed into a field and never shown. The dots are the
/// only display, the pad is the only input, and both screens - setting one and
/// unlocking with it - are the same two pieces in the same places, so the
/// gesture he learns once is the one that works everywhere.

/// Six dots, filled as digits arrive. [shake] bumps the dots sideways: a wrong
/// passcode is felt before the sentence under it is read.
class PasscodeDots extends StatelessWidget {
  const PasscodeDots({
    super.key,
    required this.p,
    required this.filled,
    this.shake = 0,
    this.error = false,
    this.dim = false,
  });

  final Palette p;
  final int filled;
  final int shake;
  final bool error;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final Color on = error ? p.neg : kAccent;
    return TweenAnimationBuilder<double>(
      key: ValueKey<int>(shake),
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      builder: (BuildContext context, double t, Widget? child) {
        final double dx = shake == 0
            ? 0
            : math.sin(t * math.pi * 6) * (1 - t) * 9;
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: Opacity(
        opacity: dim ? 0.4 : 1,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            for (int i = 0; i < 6; i++)
              Container(
                width: 13,
                height: 13,
                margin: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < filled ? on : Colors.transparent,
                  border: Border.all(
                    color: i < filled ? on : p.ink3,
                    width: 1.6,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 1-9, then 0 with a delete key either side of it. [onCheck] adds the tick that
/// the unlock screen uses; the setup flow does not need it, because six digits
/// are enough on their own.
class PasscodeKeypad extends StatelessWidget {
  const PasscodeKeypad({
    super.key,
    required this.p,
    required this.onDigit,
    required this.onDelete,
    this.onCheck,
    this.enabled = true,
  });

  final Palette p;
  final void Function(String d) onDigit;
  final VoidCallback onDelete;
  final VoidCallback? onCheck;
  final bool enabled;

  Widget _key(String label, {VoidCallback? onTap, IconData? icon}) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      behavior: HitTestBehavior.opaque,
      child: Opacity(
        opacity: enabled ? 1 : 0.35,
        child: Container(
          width: 74,
          height: 56,
          alignment: Alignment.center,
          margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: p.surface2,
            border: Border.all(color: p.ring),
          ),
          child: icon != null
              ? Icon(icon, size: 20, color: p.ink2)
              : Text(
                  label,
                  textDirection: TextDirection.ltr,
                  style: MoneyText.base(
                    p,
                    size: 22,
                    w: FontWeight.w600,
                    height: 1.1,
                    tracking: 0,
                  ),
                ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // The digits stay left to right in both languages: they are Latin numerals
    // and the hand knows where they are. Flipping the rows would put 3 where 1
    // was.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final List<String> row in <List<String>>[
            <String>['1', '2', '3'],
            <String>['4', '5', '6'],
            <String>['7', '8', '9'],
          ])
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                for (final String d in row) _key(d, onTap: () => onDigit(d)),
              ],
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              if (onCheck != null)
                _key('', onTap: onCheck, icon: Icons.check_rounded)
              else
                const SizedBox(width: 84, height: 66),
              _key('0', onTap: () => onDigit('0')),
              _key('', onTap: onDelete, icon: Icons.backspace_outlined),
            ],
          ),
        ],
      ),
    );
  }
}

/// The line under the dots: what went wrong, or what to do next. It always
/// occupies the same height, so the pad never jumps when a message appears.
class PasscodeNote extends StatelessWidget {
  const PasscodeNote({
    super.key,
    required this.p,
    required this.text,
    this.bad = false,
  });
  final Palette p;
  final String text;
  final bool bad;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 34,
      child: Center(
        child: Text(
          text,
          textAlign: TextAlign.center,
          maxLines: 2,
          style: MoneyText.base(
            p,
            size: 12,
            w: bad ? FontWeight.w600 : FontWeight.w500,
            color: bad ? p.neg : p.ink3,
            height: 1.3,
            tracking: 0,
          ),
        ),
      ),
    );
  }
}

/// Six dots and a pad, as one block, so both screens stay in step.
class PasscodeEntry extends StatelessWidget {
  const PasscodeEntry({
    super.key,
    required this.p,
    required this.t,
    required this.filled,
    required this.onDigit,
    required this.onDelete,
    required this.note,
    this.bad = false,
    this.shake = 0,
    this.enabled = true,
    this.onCheck,
  });

  final Palette p;
  final MoneyStrings t;
  final int filled;
  final void Function(String d) onDigit;
  final VoidCallback onDelete;
  final String note;
  final bool bad;
  final int shake;
  final bool enabled;
  final VoidCallback? onCheck;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        PasscodeDots(p: p, filled: filled, shake: shake, error: bad),
        const SizedBox(height: 6),
        PasscodeNote(p: p, text: note, bad: bad),
        const SizedBox(height: 4),
        PasscodeKeypad(
          p: p,
          onDigit: onDigit,
          onDelete: onDelete,
          onCheck: onCheck,
          enabled: enabled,
        ),
      ],
    );
  }
}
