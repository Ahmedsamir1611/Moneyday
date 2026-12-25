/// The admin app's tokens, taken from the main app's own token layer rather
/// than invented: the same navy, the same accent set, the same spacing scale
/// and radii, so the panel reads as the same product.
library;

import 'package:flutter/material.dart';

/// The brand navy the mark is drawn in.
const Color kNavy = Color(0xFF0B1748);

/// The deep end the hero card fades to.
const Color kDeepAnchor = Color(0xFF101A33);

class Accent {
  const Accent({required this.id, required this.en, required this.ar, required this.fill, required this.tint});
  final String id;
  final String en;
  final String ar;
  final Color fill;
  final Color tint;
}

const Accent kAccentIndigo = Accent(
  id: 'indigo', en: 'Indigo', ar: 'نيلي',
  fill: Color(0xFF3F68E8), tint: Color(0xFF7B98F5),
);
const Accent kAccentTeal = Accent(
  id: 'teal', en: 'Teal', ar: 'فيروزي',
  fill: Color(0xFF0F766E), tint: Color(0xFF5EC8BE),
);
const Accent kAccentForest = Accent(
  id: 'forest', en: 'Forest', ar: 'أخضر',
  fill: Color(0xFF2F6B4F), tint: Color(0xFF6FBF97),
);
const Accent kAccentViolet = Accent(
  id: 'violet', en: 'Violet', ar: 'بنفسجي',
  fill: Color(0xFF5B3FD0), tint: Color(0xFFA28CF0),
);
const Accent kAccentRose = Accent(
  id: 'rose', en: 'Rose', ar: 'وردي',
  fill: Color(0xFF8C2F7A), tint: Color(0xFFD97FC5),
);
const Accent kAccentSlate = Accent(
  id: 'slate', en: 'Slate', ar: 'رمادي',
  fill: Color(0xFF3F4D63), tint: Color(0xFF9FB0C8),
);

const List<Accent> kAccents = <Accent>[
  kAccentIndigo, kAccentTeal, kAccentForest,
  kAccentViolet, kAccentRose, kAccentSlate,
];

/// The accent the app is drawing with. Set from the signed-in admin's own
/// profile, so the panel matches the app on the same phone.
Color kAccent = kAccentIndigo.fill;
Color kAccentTint = kAccentIndigo.tint;

void applyAccent(Accent a) {
  kAccent = a.fill;
  kAccentTint = a.tint;
}

Accent accentById(String id) {
  for (final Accent a in kAccents) {
    if (a.id == id) return a;
  }
  return kAccentIndigo;
}

class Space {
  static const double s1 = 4;
  static const double s2 = 8;
  static const double s3 = 12;
  static const double s4 = 16;
  static const double s5 = 24;
  static const double s6 = 32;
  static const double page = 18;
  static const double cardGap = 16;
}

class Radii {
  static const double hero = 28;
  static const double card = 24;
  static const double panel = 22;
  static const double tile = 20;
  static const double chip = 12;
}

/// The two palettes. Dark is true black, flat, no glow.
class Palette {
  const Palette({
    required this.bright, required this.canvas, required this.surface,
    required this.surface2, required this.dock, required this.sheet,
    required this.ink, required this.ink2, required this.ink3,
    required this.ring, required this.rim, required this.track,
    required this.pos, required this.neg,
  });

  final bool bright;
  final Color canvas, surface, surface2, dock, sheet, ink, ink2, ink3, ring, rim, track, pos, neg;

  Color get accentText => bright ? kAccent : kAccentTint;
  LinearGradient get heroGradient => LinearGradient(
        begin: const Alignment(-0.6, -1),
        end: const Alignment(0.6, 1),
        colors: <Color>[
          Color.lerp(kAccent, Colors.black, 0.42)!,
          Color.lerp(kAccent, Colors.black, 0.16)!,
          kAccent,
        ],
        stops: const <double>[0, 0.45, 1],
      );

  static const Palette dark = Palette(
    bright: false,
    canvas: Color(0xFF000000),
    surface: Color(0xFF0A0C10),
    surface2: Color(0xFF141922),
    dock: Color(0xFF0A0C10),
    sheet: Color(0xFF141922),
    ink: Color(0xFFF4F6FA),
    ink2: Color(0xFF8B93A3),
    ink3: Color(0xFF5A6274),
    ring: Color(0xFF1B1F27),
    rim: Color(0xFF232936),
    track: Color(0xFF1B1F27),
    pos: Color(0xFF3DD68C),
    neg: Color(0xFFFF6B6B),
  );

  static const Palette light = Palette(
    bright: true,
    canvas: Color(0xFFF7F8FB),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFF1F3F8),
    dock: Color(0xFFFFFFFF),
    sheet: Color(0xFFFFFFFF),
    ink: Color(0xFF0B0F16),
    ink2: Color(0xFF5C6474),
    ink3: Color(0xFF8B93A3),
    ring: Color(0xFFE3E7EF),
    rim: Color(0xFFD6DBE6),
    track: Color(0xFFE3E7EF),
    pos: Color(0xFF12A05C),
    neg: Color(0xFFD93B3B),
  );
}

/// Arabic-Indic digits, the same conversion the app uses.
const List<String> _arabicIndic = <String>['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];

String localizeDigits(String v, {required bool ar}) {
  if (!ar) return v;
  final StringBuffer b = StringBuffer();
  for (final int c in v.codeUnits) {
    if (c >= 0x30 && c <= 0x39) {
      b.write(_arabicIndic[c - 0x30]);
    } else {
      b.write(String.fromCharCode(c));
    }
  }
  return b.toString();
}
