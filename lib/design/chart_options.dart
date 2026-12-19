import 'package:flutter/material.dart';

import 'components.dart';
import 'theme.dart';
import 'tokens.dart';

/// Four shapes for the Analysis series, drawn side by side for a choice rather
/// than for a fix. Each takes the same points the line chart takes - one per
/// day for a month, one per month for a range - so the comparison is the shape
/// and nothing else.
///
/// All four are judged first on the month he actually has: one entry of 5 EGP
/// on day 19 and nothing else, which is the case a line chart handles worst.

/// 1. A month as a strip of days. Every day is a cell, so a day with no
/// spending is visibly empty rather than drawn as a zero, and the one day that
/// has something stands out without needing a spike to be legible.
class CalendarStripChart extends StatelessWidget {
  const CalendarStripChart({
    super.key,
    required this.points,
    required this.color,
    required this.p,
    this.caption = '',
  });

  final List<ChartPoint> points;
  final Color color;
  final Palette p;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final double max = points.fold<double>(0, (double a, ChartPoint c) => c.b > a ? c.b : a);
    const int cols = 10;
    final int rows = (points.length + cols - 1) ~/ cols;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (int r = 0; r < rows; r++)
          Padding(
            padding: EdgeInsets.only(bottom: r == rows - 1 ? 0 : 5),
            child: Row(
              children: <Widget>[
                for (int c = 0; c < cols; c++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 5),
                      child: _cell(points, r * cols + c, max),
                    ),
                  ),
              ],
            ),
          ),
        if (caption.isNotEmpty) ...<Widget>[
          const SizedBox(height: 9),
          Text(
            caption,
            style: MoneyText.base(p, size: 11, color: p.ink3, height: 1.2, tracking: 0),
          ),
        ],
      ],
    );
  }

  Widget _cell(List<ChartPoint> pts, int i, double max) {
    if (i >= pts.length) return const SizedBox(height: 26);
    final double v = pts[i].b;
    final double f = max <= 0 ? 0 : (v / max).clamp(0.0, 1.0);
    return Container(
      height: 26,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: v <= 0
            ? p.surface2
            : Color.alphaBlend(color.withValues(alpha: 0.18 + 0.62 * f), p.surface2),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: v <= 0 ? p.ring : Colors.transparent),
      ),
      child: Text(
        '${i + 1}',
        style: MoneyText.base(
          p,
          size: 9,
          w: v <= 0 ? FontWeight.w400 : FontWeight.w600,
          color: v <= 0 ? p.ink3 : (f > 0.55 ? Colors.white : p.ink),
          height: 1,
          tracking: 0,
        ),
      ),
    );
  }
}

/// 2. One column a day, from a shared baseline. Empty days are a hairline
/// rather than nothing, so the month reads as a full month with one column
/// standing up in it.
class DailyColumnChart extends StatelessWidget {
  const DailyColumnChart({
    super.key,
    required this.points,
    required this.color,
    required this.p,
    this.caption = '',
    this.height = 148,
  });

  final List<ChartPoint> points;
  final Color color;
  final Palette p;
  final String caption;
  final double height;

  @override
  Widget build(BuildContext context) {
    final double max = points.fold<double>(0, (double a, ChartPoint c) => c.b > a ? c.b : a);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          height: height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              for (final ChartPoint c in points)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 2),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: <Widget>[
                        Container(
                          height: c.b <= 0 || max <= 0
                              ? 2
                              : (c.b / max * (height - 2)).clamp(2.0, height),
                          decoration: BoxDecoration(
                            color: c.b <= 0 ? p.ring : color,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _ticks(points),
        if (caption.isNotEmpty) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            caption,
            style: MoneyText.base(p, size: 11, color: p.ink3, height: 1.2, tracking: 0),
          ),
        ],
      ],
    );
  }
}

/// 3. The month added up as it went. One rising line: what has been spent by
/// each day, so the question it answers is "how is the month going", not "what
/// happened on the 19th".
class CumulativeAreaChart extends StatelessWidget {
  const CumulativeAreaChart({
    super.key,
    required this.points,
    required this.color,
    required this.p,
    this.caption = '',
    this.height = 148,
  });

  final List<ChartPoint> points;
  final Color color;
  final Palette p;
  final String caption;
  final double height;

  @override
  Widget build(BuildContext context) {
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(
            painter: _CumulativePainter(
              points: points,
              color: color,
              baseline: p.ring,
              rtl: rtl,
            ),
          ),
        ),
        const SizedBox(height: 8),
        _ticks(points),
        if (caption.isNotEmpty) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            caption,
            style: MoneyText.base(p, size: 11, color: p.ink3, height: 1.2, tracking: 0),
          ),
        ],
      ],
    );
  }
}

class _CumulativePainter extends CustomPainter {
  _CumulativePainter({
    required this.points,
    required this.color,
    required this.baseline,
    required this.rtl,
  });

  final List<ChartPoint> points;
  final Color color;
  final Color baseline;
  final bool rtl;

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

    // A day with nothing adds nothing, so the line holds its height. That is
    // the honest shape for a month with one entry: flat, then one step.
    final Path line = Path();
    for (int i = 0; i < sums.length; i++) {
      final double x = rtl
          ? w - (sums.length == 1 ? 0 : i / (sums.length - 1) * w)
          : (sums.length == 1 ? 0 : i / (sums.length - 1) * w);
      final double y = h - (sums[i] / max * (h - 6));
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
          colors: <Color>[color.withValues(alpha: 0.28), color.withValues(alpha: 0.02)],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(Offset(0, h), Offset(w, h), Paint()..color = baseline);
  }

  @override
  bool shouldRepaint(covariant _CumulativePainter old) =>
      old.points != points || old.color != color || old.rtl != rtl;
}

/// 4. Weeks rather than days: five blocks, each the week's total. The month
/// keeps its shape and a single entry is one small block instead of a spike
/// next to twenty-nine nothings.
class WeekBlockChart extends StatelessWidget {
  const WeekBlockChart({
    super.key,
    required this.points,
    required this.color,
    required this.p,
    this.caption = '',
    this.height = 148,
  });

  final List<ChartPoint> points;
  final Color color;
  final Palette p;
  final String caption;
  final double height;

  @override
  Widget build(BuildContext context) {
    final List<double> weeks = <double>[];
    for (int i = 0; i < points.length; i += 7) {
      double s = 0;
      for (int j = i; j < i + 7 && j < points.length; j++) {
        s += points[j].b;
      }
      weeks.add(s);
    }
    final double max = weeks.fold<double>(0, (double a, double b) => b > a ? b : a);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          height: height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              for (int i = 0; i < weeks.length; i++)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: i == weeks.length - 1 ? 0 : 8),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: <Widget>[
                        Text(
                          weeks[i] <= 0 ? '' : _short(weeks[i]),
                          style: MoneyText.base(
                            p,
                            size: 10,
                            w: FontWeight.w600,
                            color: p.ink2,
                            height: 1,
                            tracking: 0,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          height: weeks[i] <= 0 || max <= 0
                              ? 3
                              : (weeks[i] / max * (height - 26)).clamp(3.0, height - 26),
                          decoration: BoxDecoration(
                            color: weeks[i] <= 0 ? p.ring : color,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            for (int i = 0; i < weeks.length; i++)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: i == weeks.length - 1 ? 0 : 8),
                  child: Text(
                    '${i + 1}',
                    textAlign: TextAlign.center,
                    style: MoneyText.base(
                      p,
                      size: 10,
                      color: p.ink3,
                      height: 1,
                      tracking: 0,
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (caption.isNotEmpty) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            caption,
            style: MoneyText.base(p, size: 11, color: p.ink3, height: 1.2, tracking: 0),
          ),
        ],
      ],
    );
  }

  static String _short(double v) {
    if (v >= 1000) return '${(v / 1000).toStringAsFixed(v >= 10000 ? 0 : 1)}k';
    return v.toStringAsFixed(0);
  }
}

/// The day numbers under a chart, from the points' own ticks, so all four
/// shapes are read the same way.
Widget _ticks(List<ChartPoint> points) {
  return Row(
    children: <Widget>[
      for (final ChartPoint c in points)
        Expanded(
          child: Text(
            c.tick,
            textAlign: TextAlign.center,
            // One line, never wrapped: in a thirty column strip each column is
            // about eleven points wide, and a two digit day broke into "3" over
            // "0" under the bars.
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.visible,
            style: const TextStyle(fontSize: 9, height: 1, color: Color(0xFF7A7A85)),
          ),
        ),
    ],
  );
}
