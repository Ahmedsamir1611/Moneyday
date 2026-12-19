import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../data/store.dart';
import '../i18n/strings.dart';

export '../i18n/strings.dart';
import 'tokens.dart';

const String kFont = 'Plex';
const List<String> kFontFallback = <String>['PlexArabic'];
const String kMono = 'PlexMono';

/// Carries the active palette and copy down the tree.
class MoneyScope extends InheritedWidget {
  const MoneyScope({
    super.key,
    required this.palette,
    required this.strings,
    required this.rtl,
    required this.store,
    required super.child,
  });

  final Palette palette;
  final MoneyStrings strings;
  final bool rtl;
  final MoneyStore store;

  static MoneyScope of(BuildContext context) {
    final MoneyScope? s = context
        .dependOnInheritedWidgetOfExactType<MoneyScope>();
    assert(s != null, 'MoneyScope missing above this widget');
    return s!;
  }

  @override
  bool updateShouldNotify(MoneyScope old) =>
      old.palette != palette || old.strings != strings || old.rtl != rtl;
}

/// Text styles, sized from the web app's type scale.
class MoneyText {
  static TextStyle base(
    Palette p, {
    double size = 15,
    FontWeight w = FontWeight.w400,
    Color? color,
    double height = 1.4,
    double tracking = -0.011,
  }) {
    return TextStyle(
      fontFamily: kFont,
      fontFamilyFallback: kFontFallback,
      fontSize: size,
      fontWeight: w,
      color: color ?? p.ink,
      height: height,
      letterSpacing: size * tracking,
    );
  }

  /// The small label above a hero number. It is the section-head style, so the
  /// same letters shape the same way in both places; only the colour changes.
  static TextStyle heroLabel(Palette p, {Color? color}) =>
      label(p, color: color);

  /// .mt-hero-label / .mt-k  -  10.5 / 700 / .075em / uppercase
  static TextStyle label(Palette p, {Color? color}) => TextStyle(
    fontFamily: kFont,
    fontFamilyFallback: kFontFallback,
    fontSize: 10.5,
    fontWeight: FontWeight.w700,
    letterSpacing: 10.5 * 0.075,
    color: color ?? p.ink2,
  );

  /// .mt-hero-value  -  44 / 760 / -.045em / tabular
  static TextStyle hero(Palette p) => TextStyle(
    fontFamily: kFont,
    fontFamilyFallback: kFontFallback,
    fontSize: 44,
    fontWeight: FontWeight.w700,
    letterSpacing: 44 * -0.045,
    height: 1.02,
    color: Colors.white,
    fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
  );

  /// .mt-h
  static TextStyle h(Palette p) =>
      base(p, size: 15.5, w: FontWeight.w700, tracking: -0.022, height: 1.3);

  /// .mt-link
  static TextStyle link(Palette p) =>
      base(p, size: 12.5, w: FontWeight.w500, color: p.accentText, height: 1);

  /// .mt-tag  -  mono, 10, uppercase, .06em
  static TextStyle tag(Palette p, {Color? color}) => TextStyle(
    fontFamily: kMono,
    fontSize: 10,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.6,
    color: color ?? p.ink2,
  );
}

/// Paints the app canvas: linear base plus two radial glows.
class CanvasBackground extends StatelessWidget {
  const CanvasBackground({super.key, required this.spec, required this.child});
  final CanvasSpec spec;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _CanvasPainter(spec), child: child);
  }
}

class _CanvasPainter extends CustomPainter {
  _CanvasPainter(this.spec);
  final CanvasSpec spec;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    final Paint base = Paint()
      ..shader = ui.Gradient.linear(
        rect.topCenter,
        rect.bottomCenter,
        <Color>[spec.top, spec.mid, spec.bottom],
        <double>[0, spec.midStop, 1],
      );
    canvas.drawRect(rect, base);

    _glow(
      canvas,
      rect,
      spec.glow1,
      spec.glow1Center,
      spec.glow1Radius,
      spec.glow1Stop,
    );
    _glow(
      canvas,
      rect,
      spec.glow2,
      spec.glow2Center,
      spec.glow2Radius,
      spec.glow2Stop,
    );
  }

  void _glow(
    Canvas canvas,
    Rect rect,
    Color color,
    Offset centerFrac,
    double radiusFrac,
    double stop,
  ) {
    final Offset c = Offset(
      rect.width * centerFrac.dx,
      rect.height * centerFrac.dy,
    );
    final double r = rect.width * radiusFrac;
    final Paint p = Paint()
      ..shader = ui.Gradient.radial(
        c,
        r,
        <Color>[color, color.withValues(alpha: 0)],
        <double>[0, stop],
      );
    canvas.drawRect(rect, p);
  }

  @override
  bool shouldRepaint(_CanvasPainter old) => old.spec != spec;
}

/// The standard card chrome: surface, hairline ring, inner top highlight.
BoxDecoration cardDecoration(
  Palette p, {
  double radius = Radii.panel,
  Color? color,
}) {
  return BoxDecoration(
    color: color ?? p.surface,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: p.ring, width: 1),
    boxShadow: <BoxShadow>[
      if (p.rim.a > 0)
        BoxShadow(
          color: p.rim,
          offset: const Offset(0, 1),
          blurRadius: 0,
          spreadRadius: 0,
        ),
    ],
  );
}
