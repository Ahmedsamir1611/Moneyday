import 'dart:ui' show Offset;
import 'package:flutter/material.dart';

/// Moneyday design tokens.
///
/// Transcribed from the shipped web app's token layer (the `--ml-*` /
/// `--accent` block served by https://moneyloops.pages.dev), so the Flutter
/// build reads the same values instead of inventing new ones.
const Color kDeepAnchor = Color(0xFF101A33); // accent-deep anchor

/// The hero card is navy in both modes and does not follow the accent, so the
/// big figure keeps one home whatever colour he picks. The accent still carries
/// the buttons, the dock, the FAB, links, selected states and the chart.
/// The hero's deep end: the accent itself, darkened, so the card never brings
/// in a hue the accent does not have.
Color heroDeepOf(Color accent) => Color.lerp(accent, Colors.black, 0.42)!;

/// The hero's middle stop: the same hue, a little deeper than the accent.
Color heroMidOf(Color accent) => Color.lerp(accent, Colors.black, 0.16)!;

/// One accent, in the web app's own vocabulary and with its own pair of
/// values: [fill] is what white text sits on and what the accent looks like as
/// text on a light surface, [tint] is the accent as text on a dark surface, and
/// [soft] is the partner the hero gradient fades to.
class Accent {
  const Accent({
    required this.id,
    required this.en,
    required this.ar,
    required this.fill,
    required this.tint,
    required this.soft,
  });
  final String id;
  final String en;
  final String ar;
  final Color fill;
  final Color tint;
  final Color soft;
}

const Accent kAccentIndigo = Accent(
  id: 'indigo',
  en: 'Indigo',
  ar: 'نيلي',
  fill: Color(0xFF3F68E8),
  tint: Color(0xFF7B98F5),
  soft: Color(0xFF7B5CF0),
);

/// Six of the web app's ten accents. Each one was measured in both modes on
/// the three things that carry it: white text on the fill, the fill as text on
/// a light surface, the tint as text on a dark surface. The four left out are
/// left out for the reasons the build report gives, not for contrast.
const List<Accent> kAccents = <Accent>[
  kAccentIndigo,
  Accent(id: 'teal', en: 'Teal', ar: 'جنزاري', fill: Color(0xFF0F766E), tint: Color(0xFF4FB3A9), soft: Color(0xFF2FA39A)),
  Accent(id: 'forest', en: 'Forest', ar: 'حرجي', fill: Color(0xFF2F6B4F), tint: Color(0xFF6AA88A), soft: Color(0xFF4E9A76)),
  Accent(id: 'violet', en: 'Violet', ar: 'بنفسجي', fill: Color(0xFF5B3FD0), tint: Color(0xFF9B85EC), soft: Color(0xFF7F63E6)),
  Accent(id: 'rose', en: 'Rose', ar: 'وردي', fill: Color(0xFF8C2F7A), tint: Color(0xFFC47AB2), soft: Color(0xFFB25C9E)),
  Accent(id: 'slate', en: 'Slate', ar: 'رمادي أزرق', fill: Color(0xFF3F4D63), tint: Color(0xFF7F8EA3), soft: Color(0xFF5F7189)),
];

Accent accentById(String id) {
  for (final Accent a in kAccents) {
    if (a.id == id) return a;
  }
  return kAccentIndigo;
}

/// The accent the app is drawing with right now. The store sets it from the
/// saved choice before the first frame and again whenever he picks another
/// one, and the whole tree repaints on that change, so every screen, every
/// sheet and the Appearance previews read the same value.
Color kAccent = kAccentIndigo.fill;
Color kAccentSecond = kAccentIndigo.soft;
Color kAccentTint = kAccentIndigo.tint;

void applyAccent(Accent a) {
  kAccent = a.fill;
  kAccentSecond = a.soft;
  kAccentTint = a.tint;
}

class Radii {
  static const double hero = 28;
  static const double card = 24;
  static const double panel = 22;
  static const double tile = 20;
  static const double chip = 12;
  static const double control = 999;
}

class Space {
  static const double s1 = 4;
  static const double s2 = 8;
  static const double s3 = 12;
  static const double s4 = 16;
  static const double s5 = 24;
  static const double s6 = 32;
  static const double page = 18; // --pad-page
  static const double cardGap = 16; // --gap-card
}

/// The canvas gradient: one linear base plus two radial glows, the same layers
/// the web app paints behind every screen.
class CanvasSpec {
  const CanvasSpec({
    required this.top,
    required this.mid,
    required this.bottom,
    required this.midStop,
    required this.glow1,
    required this.glow1Center,
    required this.glow1Radius,
    required this.glow1Stop,
    required this.glow2,
    required this.glow2Center,
    required this.glow2Radius,
    required this.glow2Stop,
  });
  final Color top;
  final Color mid;
  final Color bottom;
  final double midStop;
  final Color glow1;
  final Offset glow1Center;
  final double glow1Radius;
  final double glow1Stop;
  final Color glow2;
  final Offset glow2Center;
  final double glow2Radius;
  final double glow2Stop;
}

class Palette {
  const Palette({
    required this.bright,
    required this.canvas,
    required this.surface,
    required this.surface2,
    required this.dock,
    required this.sheet,
    required this.ink,
    required this.ink2,
    required this.ink3,
    required this.ring,
    required this.rim,
    required this.track,
    required this.pos,
    required this.neg,
    required this.warn,
    required this.canvasSpec,
  });

  final bool bright;
  final Color canvas;
  final Color surface;
  final Color surface2;
  final Color dock;
  final Color sheet;
  final Color ink;
  final Color ink2;
  final Color ink3;
  final Color ring;
  final Color rim;
  final Color track;
  final Color pos;
  final Color neg;
  final Color warn;
  final CanvasSpec canvasSpec;

  /// --accent-deep: color-mix(in srgb, accent 72%, #101a33)
  Color get accentDeep => Color.lerp(kDeepAnchor, kAccent, 0.72)!;

  /// --accent-wash: accent at 16%
  Color get accentWash => kAccent.withValues(alpha: 0.16);

  /// --accent-line: accent at 38%
  Color get accentLine => kAccent.withValues(alpha: 0.38);

  /// --accent-bloom: accent at 50%, the hero's shadow
  Color get accentBloom => kAccent.withValues(alpha: 0.50);

  /// The hero card, built only from the chosen accent's own hue: deep at the
  /// top corner where the label and the figure sit, the accent across the
  /// middle, the same hue lifted at the far corner. No second colour, so blue
  /// reads navy and rose reads deep rose.
  LinearGradient get heroGradient => LinearGradient(
        begin: const Alignment(-0.6, -1),
        end: const Alignment(0.6, 1),
        colors: <Color>[heroDeepOf(kAccent), heroMidOf(kAccent), kAccent],
        stops: const <double>[0, 0.45, 1],
      );

  /// The hero's shadow. On black a shadow is swallowed, so dark mode separates
  /// the card by its own hairline edge instead; light mode keeps the shadow.
  Color get heroShadow => bright ? heroDeepOf(kAccent).withValues(alpha: 0.30) : Colors.transparent;

  /// The accent as text: the fill on a light surface, the tint on a dark one.
  /// The tint is the value the web app ships for exactly this, and the fill is
  /// the one that clears 4.5:1 on white.
  Color get accentText => bright ? kAccent : kAccentTint;

  static const Palette dark = Palette(
    bright: false,
    // True black page, and a ladder above it: card, sheet, raised control.
    // On black the old tinted-navy steps were invisible, so each surface now
    // carries its own tone and the hairline is strong enough to be the edge.
    canvas: Color(0xFF000000),
    surface: Color(0xFF101014),
    surface2: Color(0xFF1B1B21),
    dock: Color(0xFF141419),
    sheet: Color(0xFF17171C),
    ink: Color(0xFFFFFFFF),
    ink2: Color(0xCFFFFFFF),
    ink3: Color(0xA6FFFFFF),
    ring: Color(0x24FFFFFF),
    rim: Color(0x1AFFFFFF),
    track: Color(0x26FFFFFF),
    pos: Color(0xFF3ED598),
    neg: Color(0xFFFF6B81),
    warn: Color(0xFFFFC46B),
    // No glow: on black the tint read as a stain rather than depth.
    canvasSpec: CanvasSpec(
      top: Color(0xFF000000),
      mid: Color(0xFF000000),
      bottom: Color(0xFF000000),
      midStop: 0.46,
      glow1: Color(0x00000000),
      glow1Center: Offset(0.98, -0.16),
      glow1Radius: 1.15,
      glow1Stop: 0.58,
      glow2: Color(0x00000000),
      glow2Center: Offset(-0.06, 0.06),
      glow2Radius: 0.85,
      glow2Stop: 0.62,
    ),
  );

  static const Palette light = Palette(
    bright: true,
    canvas: Color(0xFFF1F3FB),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFEEF1FA),
    dock: Color(0xFFFFFFFF),
    sheet: Color(0xFFFFFFFF),
    ink: Color(0xFF0D1430),
    ink2: Color(0xC7101840),
    ink3: Color(0x9E101840),
    ring: Color(0x1C101840),
    rim: Color(0x00FFFFFF),
    track: Color(0x1F101840),
    pos: Color(0xFF2F9E8F),
    neg: Color(0xFFE0705F),
    warn: Color(0xFFB3741A),
    // One flat page colour, no wash and no glow: depth comes from the white
    // cards and their edges, so the card hairline is a touch stronger here.
    canvasSpec: CanvasSpec(
      top: Color(0xFFF1F3FB),
      mid: Color(0xFFF1F3FB),
      bottom: Color(0xFFF1F3FB),
      midStop: 0.52,
      glow1: Color(0x00000000),
      glow1Center: Offset(0.88, -0.10),
      glow1Radius: 1.20,
      glow1Stop: 0.58,
      glow2: Color(0x00000000),
      glow2Center: Offset(-0.08, 0.04),
      glow2Radius: 0.80,
      glow2Stop: 0.60,
    ),
  );
}


/// The real bottom inset: the phone's gesture band. viewPadding keeps it even
/// when something above has already taken padding.bottom, so the dock, the Add
/// button and the scroll views behind them all use this one number.
double bottomInset(BuildContext context) {
  final MediaQueryData m = MediaQuery.of(context);
  return m.viewPadding.bottom > m.padding.bottom ? m.viewPadding.bottom : m.padding.bottom;
}


/// One glyph per built-in category, chosen so it reads at a glance. A category
/// he adds himself has no match, so it gets the neutral category mark rather
/// than a guess at what it might mean.
IconData categoryIcon(String id) {
  switch (id) {
    case 'c1':
      return Icons.shopping_basket_rounded;
    case 'c2':
      return Icons.restaurant_rounded;
    case 'c3':
      return Icons.directions_car_rounded;
    case 'c4':
      return Icons.home_rounded;
    case 'c5':
      return Icons.favorite_rounded;
    case 'c6':
      return Icons.work_rounded;
    case 'c7':
      return Icons.laptop_mac_rounded;
    case 'c8':
      return Icons.redeem_rounded;
    case 'c9':
      return Icons.card_giftcard_rounded;
    default:
      return Icons.category_rounded;
  }
}


/// The small icon set a new category can carry: eight marks with an obvious
/// meaning each, rather than the whole icon font in a list he uses every day.
const List<String> kCategoryEmoji = <String>['🍽️', '🛒', '🚗', '🏠', '❤️', '💼', '🎁', '✈️'];
