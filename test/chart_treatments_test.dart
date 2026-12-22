/// Four treatments for the Analysis chart, on one busy month with the same
/// numbers, so the only thing that changes between them is the chart.
///
/// They are renders for a choice: nothing here is wired into the screen yet.
///   CHARTS_CAPTURE=1 flutter test test/chart_treatments_test.dart --update-goldens
library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/format.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/period.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/components.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _fonts() async {
  const Map<String, List<String>> faces = <String, List<String>>{
    'Plex': <String>[
      'assets/fonts/IBMPlexSans-Regular.ttf',
      'assets/fonts/IBMPlexSans-Medium.ttf',
      'assets/fonts/IBMPlexSans-SemiBold.ttf',
      'assets/fonts/IBMPlexSans-Bold.ttf',
    ],
    'PlexArabic': <String>[
      'assets/fonts/IBMPlexSansArabic-Regular.ttf',
      'assets/fonts/IBMPlexSansArabic-Medium.ttf',
      'assets/fonts/IBMPlexSansArabic-SemiBold.ttf',
      'assets/fonts/IBMPlexSansArabic-Bold.ttf',
    ],
  };
  const String icons =
      '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  if (File(icons).existsSync()) {
    final FontLoader loader = FontLoader('MaterialIcons')
      ..addFont(
        File(icons).readAsBytes().then(
          (List<int> b) => ByteData.view(Uint8List.fromList(b).buffer),
        ),
      );
    await loader.load();
  }
  for (final MapEntry<String, List<String>> e in faces.entries) {
    final FontLoader loader = FontLoader(e.key);
    for (final String file in e.value) {
      loader.addFont(rootBundle.load(file));
    }
    await loader.load();
  }
}

/// The same month every treatment is drawn on: small spending most days, a few
/// bigger shops, one spike.
const List<double> kShape = <double>[
  35, 0, 62, 18, 0, 140, 22, 48, 0, 30, 12, 88, 0, 0, 55, 26, 34, 0, 71, 19,
  240, 0, 44, 16, 0, 58, 27, 33, 0, 1500,
];

double get kTotal => kShape.fold<double>(0, (double a, double b) => a + b);
double get kAverage => kTotal / kShape.length;
int get kPeakDay => kShape.indexOf(kShape.reduce(math.max)) + 1;

/// One: rounded bars per day, a dashed average line, the value on the tallest
/// bar only.
class _Bars extends StatelessWidget {
  const _Bars({required this.color, required this.rtl});
  final Color color;
  final bool rtl;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    return SizedBox(
      height: 150,
      child: CustomPaint(
        size: Size.infinite,
        painter: _BarsPainter(color: color, ink: p.ink3, ring: p.ring, rtl: rtl),
      ),
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter({
    required this.color,
    required this.ink,
    required this.ring,
    required this.rtl,
  });
  final Color color;
  final Color ink;
  final Color ring;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 1 || size.height <= 1) return;
    const double axis = 18;
    final double h = size.height - axis;
    final double maxV = kShape.reduce(math.max);
    final double slot = size.width / kShape.length;
    final double barW = math.max(3.0, slot * 0.52);
    final double baseline = h;
    canvas.drawLine(
      Offset(0, baseline),
      Offset(size.width, baseline),
      Paint()..color = ring,
    );
    for (int i = 0; i < kShape.length; i++) {
      final double v = kShape[i];
      final double x0 = i * slot + (slot - barW) / 2;
      final double x = rtl ? size.width - x0 - barW : x0;
      if (v > 0) {
        final double bh = (v / maxV) * (h - 12);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, baseline - bh, barW, bh),
            Radius.circular(barW / 2),
          ),
          Paint()..color = color.withValues(alpha: v == maxV ? 1 : 0.75),
        );
      }
    }
    // The average, dashed, across the whole width.
    final double avgY = baseline - (kAverage / maxV) * (h - 12);
    final Paint dash = Paint()
      ..color = ink.withValues(alpha: 0.55)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 7) {
      canvas.drawLine(Offset(x, avgY), Offset(math.min(x + 4, size.width), avgY), dash);
    }
    // The value on the tallest bar, and nothing else.
    final int peak = kShape.indexOf(maxV);
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: formatMoney(maxV),
        style: TextStyle(
          fontFamily: kFont,
          fontFamilyFallback: kFontFallback,
          fontSize: 9.5,
          color: ink,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final double px = peak * slot + slot / 2 - tp.width / 2;
    tp.paint(canvas, Offset(px.clamp(0, size.width - tp.width), 0));
  }

  @override
  bool shouldRepaint(_BarsPainter old) => false;
}

/// Two: smooth area, strong gradient, no dots, minimal axis.
class _Area extends StatelessWidget {
  const _Area({required this.color, required this.rtl});
  final Color color;
  final bool rtl;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    return SizedBox(
      height: 150,
      child: CustomPaint(
        size: Size.infinite,
        painter: _AreaPainter(color: color, ink: p.ink3, ring: p.ring, rtl: rtl),
      ),
    );
  }
}

class _AreaPainter extends CustomPainter {
  _AreaPainter({
    required this.color,
    required this.ink,
    required this.ring,
    required this.rtl,
  });
  final Color color;
  final Color ink;
  final Color ring;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 1 || size.height <= 1) return;
    final double h = size.height - 12;
    final double maxV = kShape.reduce(math.max);
    final List<Offset> pts = <Offset>[
      for (int i = 0; i < kShape.length; i++)
        Offset(
          rtl
              ? size.width - (i / (kShape.length - 1)) * size.width
              : (i / (kShape.length - 1)) * size.width,
          h - (kShape[i] / maxV) * (h - 14),
        ),
    ];
    final Path path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (int i = 1; i < pts.length; i++) {
      final Offset prev = pts[i - 1];
      final double cx = (prev.dx + pts[i].dx) / 2;
      path.cubicTo(cx, prev.dy, cx, pts[i].dy, pts[i].dx, pts[i].dy);
    }
    final Path area = Path.from(path)
      ..lineTo(pts.last.dx, h)
      ..lineTo(pts.first.dx, h)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            color.withValues(alpha: 0.55),
            color.withValues(alpha: 0.02),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, h)),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(Offset(0, h), Offset(size.width, h), Paint()..color = ring);
  }

  @override
  bool shouldRepaint(_AreaPainter old) => false;
}

/// Three: a stepped line with dots on the days money moved, read as a timeline.
class _Steps extends StatelessWidget {
  const _Steps({required this.color, required this.rtl});
  final Color color;
  final bool rtl;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    return SizedBox(
      height: 150,
      child: CustomPaint(
        size: Size.infinite,
        painter: _StepsPainter(color: color, ink: p.ink3, ring: p.ring, rtl: rtl),
      ),
    );
  }
}

class _StepsPainter extends CustomPainter {
  _StepsPainter({
    required this.color,
    required this.ink,
    required this.ring,
    required this.rtl,
  });
  final Color color;
  final Color ink;
  final Color ring;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 1 || size.height <= 1) return;
    final double h = size.height - 12;
    final double maxV = kShape.reduce(math.max);
    final double slot = size.width / kShape.length;
    double yOf(double v) => h - (v / maxV) * (h - 14);
    double xOf(int i) =>
        rtl ? size.width - (i * slot + slot / 2) : i * slot + slot / 2;
    final Path path = Path()..moveTo(xOf(0), yOf(kShape[0]));
    for (int i = 1; i < kShape.length; i++) {
      path
        ..lineTo(xOf(i), yOf(kShape[i - 1]))
        ..lineTo(xOf(i), yOf(kShape[i]));
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round,
    );
    for (int i = 0; i < kShape.length; i++) {
      if (kShape[i] <= 0) continue;
      canvas.drawCircle(Offset(xOf(i), yOf(kShape[i])), 2.6, Paint()..color = color);
    }
    canvas.drawLine(Offset(0, h), Offset(size.width, h), Paint()..color = ring);
  }

  @override
  bool shouldRepaint(_StepsPainter old) => false;
}

/// Four: the month as one strip of small bars with the peak day called out.
class _Strip extends StatelessWidget {
  const _Strip({required this.color, required this.rtl});
  final Color color;
  final bool rtl;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          height: 74,
          child: CustomPaint(
            size: Size.infinite,
            painter: _StripPainter(color: color, ring: p.ring, rtl: rtl),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${MoneyScope.of(context).strings.currency} ${formatMoney(kShape.reduce(math.max))} · day $kPeakDay',
          style: MoneyText.base(
            p,
            size: 10.5,
            w: FontWeight.w600,
            color: p.ink3,
            height: 1.2,
            tracking: 0,
          ),
        ),
      ],
    );
  }
}

class _StripPainter extends CustomPainter {
  _StripPainter({required this.color, required this.ring, required this.rtl});
  final Color color;
  final Color ring;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 1 || size.height <= 1) return;
    final double h = size.height;
    final double maxV = kShape.reduce(math.max);
    final double slot = size.width / kShape.length;
    final double barW = math.max(2.0, slot * 0.62);
    for (int i = 0; i < kShape.length; i++) {
      final double v = kShape[i];
      final double x0 = i * slot + (slot - barW) / 2;
      final double x = rtl ? size.width - x0 - barW : x0;
      final double bh = v <= 0 ? 1.5 : math.max(3.0, (v / maxV) * (h - 10));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, h - bh, barW, bh),
          Radius.circular(barW / 2),
        ),
        Paint()..color = v == maxV ? color : color.withValues(alpha: 0.45),
      );
    }
    // The peak, named: a hairline and its value, so the shape has a landmark.
    final int peak = kShape.indexOf(maxV);
    final double px = rtl
        ? size.width - (peak * slot + slot / 2)
        : peak * slot + slot / 2;
    canvas.drawLine(
      Offset(px, 0),
      Offset(px, h),
      Paint()
        ..color = color.withValues(alpha: 0.45)
        ..strokeWidth = 1,
    );
    canvas.drawLine(Offset(0, h), Offset(size.width, h), Paint()..color = ring);
  }

  @override
  bool shouldRepaint(_StripPainter old) => false;
}

/// One figure of B's 2x2, in its own card, the first one leading.
Widget _figure(Palette p, String label, String value, {bool lead = false}) {
  return Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: p.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: p.ring),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label.toUpperCase(), style: MoneyText.label(p)),
        const SizedBox(height: 4),
        Text(
          value,
          style: MoneyText.base(
            p,
            size: lead ? 26 : 17,
            w: lead ? FontWeight.w800 : FontWeight.w700,
            height: 1.1,
            tracking: 0,
          ),
        ),
      ],
    ),
  );
}

Future<void> _pump(WidgetTester tester, String lang, int which) async {
  tester.view.physicalSize = const Size(364, 560);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore store = MoneyStore();
  await store.load();
  store.uiLang = lang;
  final MoneyStrings t = MoneyStrings(lang);
  const Palette p = Palette.dark;
  final bool rtl = t.ar;
  final Color color = kAccent;
  final Widget chart = which == 0
      ? _Bars(color: color, rtl: rtl)
      : which == 1
      ? _Area(color: color, rtl: rtl)
      : which == 2
      ? _Steps(color: color, rtl: rtl)
      : _Strip(color: color, rtl: rtl);

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: MoneyScope(
        palette: p,
        strings: t,
        rtl: rtl,
        store: store,
        child: Directionality(
          textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
          child: Scaffold(
            backgroundColor: p.canvas,
            body: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              children: <Widget>[
                // The label, so the four can be told apart in a message. It is
                // the only thing here that is not direction B.
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: p.accentWash,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${which + 1}',
                        style: MoneyText.base(
                          p,
                          size: 11,
                          w: FontWeight.w800,
                          color: p.accentText,
                          height: 1.1,
                          tracking: 0,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text('B · ${t.spent}', style: MoneyText.label(p)),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: p.ring),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(t.spent.toUpperCase(), style: MoneyText.label(p)),
                      const SizedBox(height: 4),
                      Text(
                        '${formatMoney(kTotal)} ${t.currency}',
                        style: MoneyText.base(
                          p,
                          size: 24,
                          w: FontWeight.w800,
                          height: 1.1,
                          tracking: 0,
                        ),
                      ),
                      const SizedBox(height: 10),
                      chart,
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(child: _figure(p, t.income, formatMoney(24000), lead: true)),
                    const SizedBox(width: 10),
                    Expanded(child: _figure(p, t.anNet, formatMoney(21422))),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(child: _figure(p, t.anSavings, '89%')),
                    const SizedBox(width: 10),
                    Expanded(child: _figure(p, t.daily, formatMoney(kAverage))),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_fonts);

  for (int i = 0; i < 4; i++) {
    for (final String lang in <String>['en', 'ar']) {
      testWidgets(
        'chart treatment ${i + 1} $lang',
        skip: Platform.environment['CHARTS_CAPTURE'] != '1',
        (WidgetTester tester) async {
          await _pump(tester, lang, i);
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('goldens/chart_${i + 1}_$lang.png'),
          );
        },
      );
    }
  }
}
