/// The period's shape: a smooth line over the buckets that made the figure,
/// with the scale written beside it and the peak called out.
///
/// He rejected a chart with no scale and a chart made of blobs; his own design
/// is this - one line, a gradient under it, ticks on the trailing edge, dates
/// along the bottom, and the highest point marked with a dashed line and a
/// bubble carrying its amount and its date. The line is the same shape at every
/// period: the buckets change with the range, the drawing does not.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';
import 'tokens.dart';

class TrendChart extends StatelessWidget {
  const TrendChart({
    super.key,
    required this.values,
    required this.labels,
    required this.color,
    required this.tickLabel,
    this.tooltipValue = '',
    this.tooltipLabel = '',
    this.height = 132,
    this.rtl = false,
    this.endLabel = '',
  });

  /// One value per bucket of the period, quiet buckets included: a line that
  /// skipped the empty days would draw a shape the month never had.
  final List<double> values;

  /// What each bucket is called on the axis.
  final List<String> labels;
  final Color color;

  /// The scale's own numbers, already written the way the screen writes money.
  final String Function(double) tickLabel;

  /// The bubble on the highest bucket: its amount and the bucket it belongs to.
  final String tooltipValue;
  final String tooltipLabel;
  final double height;
  final bool rtl;

  /// The last day the range covers, written at the trailing edge of the axis so
  /// the picture says where it ends as well as where it starts.
  final String endLabel;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    final bool still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    Widget paint(double t) => CustomPaint(
      size: Size.infinite,
      painter: _TrendPainter(
        values: values,
        labels: labels,
        color: color,
        ink: p.ink3,
        surface: p.surface2,
        ring: p.ring,
        tickLabel: tickLabel,
        tooltipValue: tooltipValue,
        tooltipLabel: tooltipLabel,
        rtl: rtl,
        endLabel: endLabel,
        progress: t,
      ),
    );
    return SizedBox(
      height: height,
      width: double.infinity,
      child: still
          ? paint(1)
          : TweenAnimationBuilder<double>(
              // A new series is a new drawing: the line arrives again rather
              // than the old one sliding to new heights.
              key: ValueKey<String>('${values.join(',')}|${labels.join(',')}'),
              tween: Tween<double>(begin: 0, end: 1),
              duration: const Duration(milliseconds: 520),
              curve: Curves.easeOutCubic,
              builder: (BuildContext c, double t, Widget? _) => paint(t),
            ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({
    required this.values,
    required this.labels,
    required this.color,
    required this.ink,
    required this.surface,
    required this.ring,
    required this.tickLabel,
    required this.tooltipValue,
    required this.tooltipLabel,
    required this.rtl,
    required this.endLabel,
    required this.progress,
  });

  final List<double> values;
  final List<String> labels;
  final Color color;
  final Color ink;
  final Color surface;
  final Color ring;
  final String Function(double) tickLabel;
  final String tooltipValue;
  final String tooltipLabel;
  final bool rtl;
  final String endLabel;
  final double progress;

  static const double _axis = 16; // room under the plot for the dates
  static const double _top = 22; // room over the plot for the bubble

  /// A round step for the scale, so the ticks read 0 / 5k / 10k and not
  /// 0 / 4,283 / 8,566.
  static double _step(double peak) {
    if (peak <= 0) return 1;
    final double raw = peak / 4;
    final double mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
    for (final double m in <double>[1, 2, 2.5, 5, 10]) {
      if (raw <= m * mag) return m * mag;
    }
    return 10 * mag;
  }

  double _x(int i, double w, int n) =>
      n <= 1 ? w / 2 : (i / (n - 1)) * w;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || size.width <= 1 || size.height <= 1) return;
    // The scale is written on the trailing edge, so the plot stops short of it.
    final double gutter = 34;
    final double w = size.width - gutter;
    final double h = size.height - _axis - _top;
    if (w <= 10 || h <= 10) return;

    double peak = 0;
    for (final double v in values) {
      if (v > peak) peak = v;
    }
    final double step = _step(peak);
    final double top = math.max(step * 4, step);
    final int ticks = (top / step).round();

    // The scale: a label per step, right-aligned in the gutter.
    for (int i = 0; i <= ticks; i++) {
      final double v = step * i;
      final double y = _top + h - (v / top) * h;
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: tickLabel(v),
          style: TextStyle(
            fontFamily: kFont,
            fontFamilyFallback: kFontFallback,
            fontSize: 9.5,
            color: ink.withValues(alpha: 0.85),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      // The trailing edge in both directions: the scale belongs beside the
      // plot, not under the dates.
      tp.paint(canvas, Offset(size.width - tp.width, y - tp.height / 2));
    }

    // The baseline, faint: the zero the line is measured from.
    canvas.drawLine(
      Offset(0, _top + h),
      Offset(w, _top + h),
      Paint()
        ..color = ring
        ..strokeWidth = 1,
    );

    final int n = values.length;
    final List<Offset> pts = <Offset>[
      for (int i = 0; i < n; i++)
        Offset(_x(i, w, n), _top + h - (values[i] / top).clamp(0.0, 1.0) * h),
    ];

    // The curve: a smooth line through the points, drawn from the left to the
    // right as it arrives.
    final Path line = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (int i = 0; i < n - 1; i++) {
      final Offset a = pts[i];
      final Offset b = pts[i + 1];
      final double mid = (a.dx + b.dx) / 2;
      line.cubicTo(mid, a.dy, mid, b.dy, b.dx, b.dy);
    }
    final Path fill = Path.from(line)
      ..lineTo(pts.last.dx, _top + h)
      ..lineTo(pts.first.dx, _top + h)
      ..close();

    double topY = pts.first.dy;
    for (final Offset q in pts) {
      if (q.dy < topY) topY = q.dy;
    }
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, w * progress.clamp(0.0, 1.0), size.height));
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          // A wash he can see at a glance, fading to nothing at the baseline:
          // at 0.46 it measured (27, 34, 60) on a (16, 16, 20) card and read as
          // no fill at all on a phone.
          colors: <Color>[
            color.withValues(alpha: 0.85),
            color.withValues(alpha: 0.30),
            color.withValues(alpha: 0.0),
          ],
          stops: const <double>[0.0, 0.55, 1.0],
        // Anchored to the curve's own highest point, not to the top of the
        // plot: the wash is strongest right under the line at its peak and
        // reaches nothing at the baseline, the way his mockup reads.
        ).createShader(Rect.fromLTWH(0, topY, w, _top + h - topY)),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();

    // The dates along the bottom, as many as fit.
    if (labels.length == n && n > 0) {
      final int every = math.max(1, (n / 5).ceil());
      double lastLeft = double.negativeInfinity;
      // The end of the range keeps the trailing corner, so the axis says where
      // the stretch stops; a bucket label that would sit under it is dropped.
      TextPainter? end;
      double endLeft = w;
      if (endLabel.isNotEmpty) {
        end = TextPainter(
          text: TextSpan(
            text: endLabel,
            style: TextStyle(
              fontFamily: kFont,
              fontFamilyFallback: kFontFallback,
              fontSize: 9.5,
              color: ink,
            ),
          ),
          textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
        )..layout();
        endLeft = w - end.width;
      }
      for (int i = 0; i < n; i++) {
        if (i % every != 0 && i != n - 1 && i != 0) continue;
        final String text = labels[i];
        if (text.isEmpty || (end != null && i == n - 1)) continue;
        final TextPainter tp = TextPainter(
          text: TextSpan(
            text: text,
            style: TextStyle(
              fontFamily: kFont,
              fontFamilyFallback: kFontFallback,
              fontSize: 9.5,
              color: ink,
            ),
          ),
          textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
        )..layout();
        final double left = (_x(i, w, n) - tp.width / 2)
            .clamp(0.0, w - tp.width);
        if (left < lastLeft + tp.width + 6) continue;
        if (end != null && left + tp.width > endLeft - 6) continue;
        tp.paint(canvas, Offset(left, _top + h + 5));
        lastLeft = left;
      }
      end?.paint(canvas, Offset(endLeft, _top + h + 5));
    }

    if (progress < 0.999 || peak <= 0) return;

    // The highest bucket, marked: a dashed line down to the baseline, a dot,
    // and a bubble with its amount and its own date. It is the one number the
    // chart states, so it must not be the total under another name.
    int hi = 0;
    for (int i = 1; i < n; i++) {
      if (values[i] > values[hi]) hi = i;
    }
    final Offset hp = pts[hi];
    final Paint dash = Paint()
      ..color = color.withValues(alpha: 0.55)
      ..strokeWidth = 1;
    for (double y = hp.dy + 4; y < _top + h; y += 6) {
      canvas.drawLine(Offset(hp.dx, y), Offset(hp.dx, math.min(y + 3, _top + h)), dash);
    }
    canvas.drawCircle(hp, 4, Paint()..color = color);
    canvas.drawCircle(
      hp,
      2,
      Paint()..color = surface,
    );

    final TextPainter value = TextPainter(
      text: TextSpan(
        text: tooltipValue,
        style: TextStyle(
          fontFamily: kFont,
          fontFamilyFallback: kFontFallback,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: const Color(0xFFFFFFFF),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final TextPainter when = TextPainter(
      text: TextSpan(
        text: tooltipLabel,
        style: TextStyle(
          fontFamily: kFont,
          fontFamilyFallback: kFontFallback,
          fontSize: 9,
          color: const Color(0xFFB9C2D6),
        ),
      ),
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
    )..layout();
    final double bw = math.max(value.width, when.width) + 14;
    final double bh = value.height + when.height + 10;
    final double bx = (hp.dx - bw / 2).clamp(0.0, w - bw);
    final double by = math.max(0, hp.dy - bh - 8);
    final RRect bubble = RRect.fromRectAndRadius(
      Rect.fromLTWH(bx, by, bw, bh),
      const Radius.circular(7),
    );
    canvas.drawRRect(bubble, Paint()..color = const Color(0xFF1B2233));
    canvas.drawRRect(
      bubble,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = ring,
    );
    value.paint(canvas, Offset(bx + 7, by + 5));
    when.paint(canvas, Offset(bx + 7, by + 5 + value.height));
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      old.progress != progress ||
      old.values != values ||
      old.labels != labels ||
      old.rtl != rtl;
}
