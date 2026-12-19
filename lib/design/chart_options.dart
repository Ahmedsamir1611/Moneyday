import 'package:flutter/material.dart';

import 'components.dart';
import 'motion.dart';
import 'theme.dart';
import 'tokens.dart';

/// The month as a curve that only goes up: what has been spent by each day of
/// the period, drawn from the first day to the last.
///
/// One series, chosen by the Expenses/Income switch: he wanted each on its own
/// chart rather than two lines sharing axes. The shape is his choice out of
/// four; the calendar strip, the daily columns and the week blocks are gone.
class SpendCurveChart extends StatelessWidget {
  const SpendCurveChart({
    super.key,
    required this.points,
    required this.color,
    required this.p,
    this.height = 148,
  });

  /// One point a day, in period order.
  final List<ChartPoint> points;
  final Color color;
  final Palette p;

  final double height;

  @override
  Widget build(BuildContext context) {
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: kGrow,
        curve: Curves.easeOutCubic,
        builder: (BuildContext c, double t, Widget? _) => CustomPaint(
          painter: _CurvePainter(
            points: points,
            color: color,
            baseline: p.ring,
            rtl: rtl,
            progress: t,
          ),
        ),
      ),
    );
  }
}

class _CurvePainter extends CustomPainter {
  _CurvePainter({
    required this.points,
    required this.color,
    required this.baseline,
    required this.rtl,
    required this.progress,
  });

  final List<ChartPoint> points;
  final Color color;
  final Color baseline;
  final bool rtl;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    double run = 0;
    final List<double> sums = <double>[];
    for (final ChartPoint c in points) {
      run += c.b;
      sums.add(run);
    }
    final double max = run <= 0 ? 1 : run;
    final double w = size.width;
    final double h = size.height - 1;

    // Right to left in Arabic: day one starts at the leading edge, which is the
    // right, and the month grows leftwards. Same rule as every progress bar.
    double xOf(int i) => rtl
        ? w - (sums.length == 1 ? 0 : i / (sums.length - 1) * w)
        : (sums.length == 1 ? 0 : i / (sums.length - 1) * w);
    double yOf(double v) => h - (v / max * (h - 8));

    final Path line = Path();
    for (int i = 0; i < sums.length; i++) {
      final double x = xOf(i);
      final double y = yOf(sums[i] * progress);
      if (i == 0) {
        line.moveTo(x, y);
      } else {
        line.lineTo(x, y);
      }
    }
    final Path fill = Path.from(line)
      ..lineTo(rtl ? 0 : w, h)
      ..lineTo(rtl ? w : 0, h)
      ..close();

    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            color.withValues(alpha: 0.26),
            color.withValues(alpha: 0.02),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(Offset(0, h), Offset(w, h), Paint()..color = baseline);
  }

  @override
  bool shouldRepaint(covariant _CurvePainter old) =>
      old.points != points ||
      old.color != color ||
      old.rtl != rtl ||
      old.progress != progress;
}

/// The month's days under the curve, thinned to the ones a 364 point screen can
/// hold without the numbers colliding.
class CurveAxis extends StatelessWidget {
  const CurveAxis({super.key, required this.points, required this.p});

  final List<ChartPoint> points;
  final Palette p;

  @override
  Widget build(BuildContext context) {
    final int step = points.length <= 10 ? 1 : 5;
    return Row(
      children: <Widget>[
        for (int i = 0; i < points.length; i++)
          Expanded(
            child: Text(
              i == 0 || (i + 1) % step == 0 ? '${i + 1}' : '',
              textAlign: TextAlign.center,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.visible,
              style: MoneyText.base(
                p,
                size: 9,
                color: p.ink3,
                height: 1,
                tracking: 0,
              ),
            ),
          ),
      ],
    );
  }
}
