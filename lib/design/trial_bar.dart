import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/store.dart';
import '../i18n/strings.dart';
import 'theme.dart';
import 'tokens.dart';

/// The trial's two visible pieces: the strip that sits above every screen while
/// the app is running with no account, and the notice it opens.
///
/// The strip is not a toast and not a badge on a card. It is the one line that
/// has to survive every scroll, every sheet and every theme, because the person
/// using it has no account and nothing of theirs is backed up anywhere. If it
/// ever stops being visible, the app is claiming to be something it is not.
class TrialBar extends StatelessWidget {
  const TrialBar({
    super.key,
    required this.palette,
    required this.strings,
    required this.onTap,
  });

  final Palette palette;
  final MoneyStrings strings;
  final VoidCallback onTap;

  /// Amber, outside the ten accents on purpose: a trial must not be mistaken
  /// for a colour he chose, and it must not change when he changes the accent.
  static bool _light(Palette p) => p.canvas.computeLuminance() > 0.5;
  static Color fill(Palette p) =>
      _light(p) ? const Color(0xFFFFF4DC) : const Color(0xFF251C07);
  static Color ink(Palette p) =>
      _light(p) ? const Color(0xFF8A5A00) : const Color(0xFFF0C36B);
  static Color line(Palette p) => ink(p).withValues(alpha: 0.20);

  @override
  Widget build(BuildContext context) {
    final Color inkC = ink(palette);
    return Semantics(
      button: true,
      label: '${strings.trialBadge}. ${strings.trialCreateAccount}',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          height: 30,
          padding: const EdgeInsetsDirectional.only(start: 14, end: 10),
          decoration: BoxDecoration(
            color: fill(palette),
            border: Border(bottom: BorderSide(color: line(palette))),
          ),
          child: Row(
            children: <Widget>[
              Icon(Icons.science_rounded, size: 14, color: inkC),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  strings.trialBadge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MoneyText.base(
                    palette,
                    size: 11,
                    w: FontWeight.w600,
                    height: 1.2,
                    tracking: 0.1,
                    color: inkC,
                  ),
                ),
              ),
              Text(
                strings.trialCreateAccount,
                style: MoneyText.base(
                  palette,
                  size: 11,
                  w: FontWeight.w700,
                  height: 1.2,
                  tracking: 0.1,
                  color: inkC,
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 16, color: inkC),
            ],
          ),
        ),
      ),
    );
  }
}

/// What the strip opens: what a trial is, in three plain statements, and the
/// two ways out of it.
Future<void> showTrialNotice(
  BuildContext context, {
  required MoneyStore store,
  required Palette p,
  required MoneyStrings t,
}) {
  return showModalBottomSheet<void>(
    useSafeArea: true,
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (BuildContext c) => Directionality(
      textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
      child: Container(
        padding: EdgeInsets.fromLTRB(
          Space.page,
          10,
          Space.page,
          18 + bottomInset(context),
        ),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: p.ring),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: p.ring,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Text(
              t.trialTitle,
              style: MoneyText.base(
                p,
                size: 18,
                w: FontWeight.w700,
                height: 1.25,
                tracking: -0.02,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              t.trialBody,
              style: MoneyText.base(
                p,
                size: 12.5,
                height: 1.45,
                tracking: 0,
                color: p.ink2,
              ),
            ),
            const SizedBox(height: 6),
            _noticeRow(p, Icons.lock_outline_rounded, t.trialRowDevice,
                t.trialRowDeviceBody),
            _noticeRow(p, Icons.cloud_off_rounded, t.trialRowServer,
                t.trialRowServerBody),
            _noticeRow(
              p,
              Icons.delete_outline_rounded,
              t.trialDelete,
              t.trialDeleteBody,
              danger: true,
              onTap: () async {
                Navigator.of(c).pop();
                await store.deleteTrialData();
              },
            ),
            const SizedBox(height: 14),
            _primary(p, t.trialKeepAndCreate, () async {
              Navigator.of(c).pop();
              await store.leaveTrialForSignup();
            }),
            const SizedBox(height: 6),
            GestureDetector(
              onTap: () => Navigator.of(c).pop(),
              behavior: HitTestBehavior.opaque,
              child: SizedBox(
                height: 40,
                child: Center(
                  child: Text(
                    t.trialNotNow,
                    style: MoneyText.base(
                      p,
                      size: 13,
                      w: FontWeight.w600,
                      height: 1.2,
                      tracking: 0,
                      color: p.ink2,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _noticeRow(
  Palette p,
  IconData icon,
  String title,
  String body, {
  bool danger = false,
  VoidCallback? onTap,
}) {
  final Color tint = danger ? p.neg : TrialBar.ink(p);
  final Widget row = Padding(
    padding: const EdgeInsets.symmetric(vertical: 11),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: p.surface2,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: p.ring),
          ),
          child: Icon(icon, size: 18, color: tint),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: MoneyText.base(
                  p,
                  size: 12.5,
                  w: FontWeight.w700,
                  height: 1.25,
                  tracking: 0,
                  color: danger ? p.neg : p.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                body,
                style: MoneyText.base(
                  p,
                  size: 11,
                  height: 1.4,
                  tracking: 0,
                  color: p.ink2,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
  if (onTap == null) return row;
  return GestureDetector(
    onTap: onTap,
    behavior: HitTestBehavior.opaque,
    child: row,
  );
}

Widget _primary(Palette p, String label, VoidCallback onTap) {
  return GestureDetector(
    onTap: onTap,
    behavior: HitTestBehavior.opaque,
    child: Container(
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: kAccent,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: MoneyText.base(
          p,
          size: 14.5,
          w: FontWeight.w600,
          height: 1.2,
          tracking: -0.01,
          color: Colors.white,
        ),
      ),
    ),
  );
}

/// The one question a trial ever asks: keep what you made, or start clean.
///
/// It has no close button and cannot be dismissed by tapping away, because
/// either answer deletes or uploads something and a stray tap must not decide
/// it. It only ever appears on an account that was just created from a trial.
Future<bool> showTrialKeepDialog(
  BuildContext context, {
  required Palette p,
  required MoneyStrings t,
  required int entries,
  required int accounts,
  required int bills,
}) async {
  final bool? keep = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext c) => Directionality(
      textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
      child: Dialog(
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: p.ring),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                t.trialKeepTitle,
                style: MoneyText.base(
                  p,
                  size: 18,
                  w: FontWeight.w700,
                  height: 1.25,
                  tracking: -0.02,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                t.trialKeepBody(entries, accounts, bills),
                style: MoneyText.base(
                  p,
                  size: 12.5,
                  height: 1.45,
                  tracking: 0,
                  color: p.ink2,
                ),
              ),
              const SizedBox(height: 14),
              _keepOption(
                p,
                t.trialKeepYes,
                t.trialKeepYesBody,
                filled: true,
                onTap: () => Navigator.of(c).pop(true),
              ),
              const SizedBox(height: 10),
              _keepOption(
                p,
                t.trialKeepNo,
                t.trialKeepNoBody,
                filled: false,
                onTap: () => Navigator.of(c).pop(false),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  return keep ?? false;
}

Widget _keepOption(
  Palette p,
  String title,
  String body, {
  required bool filled,
  required VoidCallback onTap,
}) {
  return GestureDetector(
    onTap: onTap,
    behavior: HitTestBehavior.opaque,
    child: Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: filled ? kAccent : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        border: filled ? null : Border.all(color: p.ring),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: MoneyText.base(
              p,
              size: 14,
              w: FontWeight.w700,
              height: 1.2,
              tracking: -0.01,
              color: filled ? Colors.white : p.ink,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            body,
            style: MoneyText.base(
              p,
              size: 11,
              height: 1.4,
              tracking: 0,
              color: filled
                  ? Colors.white.withValues(alpha: 0.88)
                  : p.ink2,
            ),
          ),
        ],
      ),
    ),
  );
}

/// What a server feature says in a trial. The assistant and the receipt scan
/// both need the server, and a trial never sends anything there, so the honest
/// answer is a door to an account rather than a button that fails.
Future<void> showTrialServerNotice(
  BuildContext context, {
  required MoneyStore store,
  required Palette p,
  required MoneyStrings t,
}) {
  return showModalBottomSheet<void>(
    useSafeArea: true,
    context: context,
    backgroundColor: Colors.transparent,
    builder: (BuildContext c) => Directionality(
      textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
      child: Container(
        padding: EdgeInsets.fromLTRB(
          Space.page,
          10,
          Space.page,
          18 + bottomInset(context),
        ),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: p.ring),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: p.ring,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Text(
              t.trialAssistantTitle,
              style: MoneyText.base(
                p,
                size: 18,
                w: FontWeight.w700,
                height: 1.25,
                tracking: -0.02,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              t.trialAssistantBody,
              style: MoneyText.base(
                p,
                size: 12.5,
                height: 1.45,
                tracking: 0,
                color: p.ink2,
              ),
            ),
            const SizedBox(height: 6),
            _noticeRow(
              p,
              Icons.receipt_long_rounded,
              t.trialReceiptRow,
              t.trialReceiptRowBody,
            ),
            const SizedBox(height: 14),
            _primary(p, t.trialCreateAccount, () async {
              Navigator.of(c).pop();
              await store.leaveTrialForSignup();
            }),
            const SizedBox(height: 6),
            GestureDetector(
              onTap: () => Navigator.of(c).pop(),
              behavior: HitTestBehavior.opaque,
              child: SizedBox(
                height: 40,
                child: Center(
                  child: Text(
                    t.trialNotNow,
                    style: MoneyText.base(
                      p,
                      size: 13,
                      w: FontWeight.w600,
                      height: 1.2,
                      tracking: 0,
                      color: p.ink2,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A dashed ring, drawn rather than bordered: a trial has no account, so the
/// avatar slot holds an empty dashed circle instead of initials that would
/// suggest one exists.
class DashedCircle extends StatelessWidget {
  const DashedCircle({super.key, required this.color, this.child});

  final Color color;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashPainter(color: color),
      child: Center(child: child),
    );
  }
}

class _DashPainter extends CustomPainter {
  const _DashPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final double r = math.min(size.width, size.height) / 2 - 0.7;
    final Offset c = Offset(size.width / 2, size.height / 2);
    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    const int dashes = 14;
    const double gap = 0.42;
    final double step = (2 * math.pi) / dashes;
    for (int i = 0; i < dashes; i++) {
      final double start = i * step;
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        start,
        step * (1 - gap),
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}
