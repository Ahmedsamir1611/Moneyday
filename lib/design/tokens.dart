import 'dart:ui' show Offset;

import 'package:flutter/material.dart';

import '../data/icon_set.dart';
import '../data/ids.dart';
import '../data/taxonomy.dart';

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
  Accent(
    id: 'teal',
    en: 'Teal',
    ar: 'جنزاري',
    fill: Color(0xFF0F766E),
    tint: Color(0xFF4FB3A9),
    soft: Color(0xFF2FA39A),
  ),
  Accent(
    id: 'forest',
    en: 'Forest',
    ar: 'حرجي',
    fill: Color(0xFF2F6B4F),
    tint: Color(0xFF6AA88A),
    soft: Color(0xFF4E9A76),
  ),
  Accent(
    id: 'violet',
    en: 'Violet',
    ar: 'بنفسجي',
    fill: Color(0xFF5B3FD0),
    tint: Color(0xFF9B85EC),
    soft: Color(0xFF7F63E6),
  ),
  Accent(
    id: 'rose',
    en: 'Rose',
    ar: 'وردي',
    fill: Color(0xFF8C2F7A),
    tint: Color(0xFFC47AB2),
    soft: Color(0xFFB25C9E),
  ),
  Accent(
    id: 'slate',
    en: 'Slate',
    ar: 'رمادي أزرق',
    fill: Color(0xFF3F4D63),
    tint: Color(0xFF7F8EA3),
    soft: Color(0xFF5F7189),
  ),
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

  /// The height of a row that carries a mark and an amount, set by the account
  /// rows on Accounts. Every list of rows in the app uses it, so a list of
  /// categories on Home is as tall as a list of accounts and neither screen
  /// reads as the compressed one.
  static const double rowTall = 62;

  /// What the bottom of a list has to clear: the dock (90) plus the add button
  /// above it (56) plus one gap. It was 430, which left a band of empty screen
  /// taller than a card on every screen; the button also hides while the list
  /// moves, so the clearance is for the state it is in when the list stops.
  static const double bottomClear = 162;

  /// The pill's own height, and how far it floats off the bottom edge.
  static const double dockPill = 60;
  static const double dockLift = 16;

  /// What a scrolling screen leaves under its last row so the row can come up
  /// above the floating pill: the pill, its lift, and one gap. This is the end
  /// of the scroll, not a band the screen stops at - the list runs on behind
  /// the pill, and the page shows through around it.
  static const double dockClear = 92;

  /// What a screen with the add button over the pill leaves instead: the
  /// button's 56 plus the room it floats in, so the last row comes up clear of
  /// the button and the pill both, and no amount ends up under either.
  static const double dockBand = 154;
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
  Color get heroShadow =>
      bright ? heroDeepOf(kAccent).withValues(alpha: 0.30) : Colors.transparent;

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
  return m.viewPadding.bottom > m.padding.bottom
      ? m.viewPadding.bottom
      : m.padding.bottom;
}

/// One glyph per built-in category, chosen so it reads at a glance. A category
/// he adds himself has no match, so it gets the neutral category mark rather
/// than a guess at what it might mean.
/// The icons the category tree uses, named the way the web app names them, so a
/// category created here keeps the mark it has there. [kCategoryIcons] is the set
/// the add-category sheet offers: every mark the tree itself draws with, rather
/// than a handful, so a new category can be found and recognised.
IconData categoryIcon(String id, {String categoryId = ''}) {
  // A mark he picked from the Material set: stored as `md:<name>` so it can
  // never be confused with one of the app's own names.
  if (id.startsWith('md:')) {
    // A compile-time constant from the picker's own set: the release build can
    // see every glyph it ships, so the icon font is tree-shaken to those.
    return kIconSet[id.substring(3)] ?? Icons.category_rounded;
  }
  // Income reads as money arriving, not as a bag: the tree's own mark for these
  // is a briefcase, which at row size looks like shopping.
  if (categoryId == 'salary' ||
      categoryId == 'side-hustle' ||
      categoryId == 'income') {
    return Icons.payments_rounded;
  }
  switch (id) {
    // The five flat categories the first build shipped.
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
    case 'cart':
      return Icons.shopping_cart_rounded;
    case 'dining':
      return Icons.restaurant_rounded;
    case 'coffee':
      return Icons.local_cafe_rounded;
    case 'takeaway':
      return Icons.delivery_dining_rounded;
    case 'basket':
      return Icons.shopping_basket_rounded;
    case 'flame':
      return Icons.local_fire_department_rounded;
    case 'house':
      return Icons.home_rounded;
    case 'bolt':
      return Icons.bolt_rounded;
    case 'droplet':
      return Icons.water_drop_rounded;
    case 'globe':
      return Icons.public_rounded;
    case 'phone':
      return Icons.smartphone_rounded;
    case 'spray':
      return Icons.cleaning_services_rounded;
    case 'gear':
      return Icons.settings_rounded;
    case 'sofa':
      return Icons.chair_rounded;
    case 'receipt':
      return Icons.receipt_long_rounded;
    case 'fuel':
      return Icons.local_gas_station_rounded;
    case 'car':
      return Icons.directions_car_rounded;
    case 'bus':
      return Icons.directions_bus_rounded;
    case 'parking':
      return Icons.local_parking_rounded;
    case 'shield':
      return Icons.shield_rounded;
    case 'card':
      return Icons.credit_card_rounded;
    case 'pill':
      return Icons.medication_rounded;
    case 'heartpulse':
      return Icons.monitor_heart_rounded;
    case 'tooth':
      return Icons.medical_services_rounded;
    case 'dumbbell':
      return Icons.fitness_center_rounded;
    case 'heart':
      return Icons.favorite_rounded;
    case 'sparkle':
      return Icons.auto_awesome_rounded;
    case 'shirt':
      return Icons.checkroom_rounded;
    case 'shoe':
      return Icons.directions_walk_rounded;
    case 'scissors':
      return Icons.content_cut_rounded;
    case 'people':
      return Icons.groups_rounded;
    case 'gift':
      return Icons.card_giftcard_rounded;
    case 'ring':
      return Icons.diamond_rounded;
    case 'teddy':
      return Icons.pets_rounded;
    case 'book':
      return Icons.menu_book_rounded;
    case 'laptop':
      return Icons.laptop_mac_rounded;
    case 'box':
      return Icons.inventory_2_rounded;
    case 'cap':
      return Icons.school_rounded;
    case 'plane':
      return Icons.flight_rounded;
    case 'suitcase':
      return Icons.luggage_rounded;
    case 'briefcase':
      return Icons.work_rounded;
    case 'chart':
      return Icons.insights_rounded;
    case 'bank':
      return Icons.account_balance_rounded;
    case 'coins':
      return Icons.paid_rounded;
    case 'return':
      return Icons.undo_rounded;
    case 'repeat':
      return Icons.repeat_rounded;
    case 'film':
      return Icons.movie_rounded;
    case 'envelope':
      return Icons.mail_rounded;
    case 'plus':
      return Icons.add_rounded;
    default:
      return Icons.category_rounded;
  }
}

/// Every mark the add-category sheet offers, in the tree's own order.
const List<String> kCategoryIcons = <String>[
  'cart',
  'dining',
  'coffee',
  'takeaway',
  'basket',
  'flame',
  'house',
  'bolt',
  'droplet',
  'globe',
  'phone',
  'spray',
  'gear',
  'sofa',
  'receipt',
  'fuel',
  'car',
  'bus',
  'parking',
  'shield',
  'card',
  'pill',
  'heartpulse',
  'tooth',
  'dumbbell',
  'heart',
  'sparkle',
  'shirt',
  'shoe',
  'scissors',
  'people',
  'gift',
  'ring',
  'teddy',
  'book',
  'laptop',
  'box',
  'cap',
  'plane',
  'suitcase',
  'briefcase',
  'chart',
  'bank',
  'coins',
  'return',
  'repeat',
  'film',
  'envelope',
  'plus',
];

/// The colours a category can own. A category keeps the same one on every
/// screen and in both themes: these are category colours, not the accent, so
/// they never follow the accent he picks.
const List<Color> kCategoryPalette = <Color>[
  Color(0xFFE0A05F), // amber      food
  Color(0xFF5B8DEF), // indigo     home
  Color(0xFF4FA85C), // green      transport
  Color(0xFFD2537A), // magenta    health
  Color(0xFF3FA9C9), // cyan       personal
  Color(0xFFA05CD0), // violet     family
  Color(0xFF9DBE4E), // lime       shopping
  Color(0xFFE0688A), // rose       study
  Color(0xFF3FBFB0), // teal       trips
  Color(0xFFC9A66B), // sand       work
  Color(0xFF8A6BE0), // iris       money
  Color(0xFF7FA650), // moss       installments
  Color(0xFFC97A5B), // clay       pets
  Color(0xFF6E8CA0), // steel      life
  Color(0xFFB85CA8), // plum       income
];

/// The palette slot a category owns, before anything has to be resolved
/// against the other categories in the same bar.
///
/// A main category takes its place in the tree. It is matched by its own id and
/// by the uuid that id becomes on the account - a pulled row carries the uuid,
/// and matching only the seed id sent every main category to the hash below,
/// where two of them landed on the same colour.
int _categorySlot(String id) {
  if (id.isEmpty) return 0;
  int mainIndex = 0;
  for (final CatSeed c in kCategoryTree) {
    if (!c.isMain) continue;
    if (c.id == id || uuidOf(c.id) == id) {
      return mainIndex % kCategoryPalette.length;
    }
    mainIndex++;
  }
  int hash = 0;
  for (final int unit in id.codeUnits) {
    hash = (hash * 31 + unit) & 0x7fffffff;
  }
  return hash % kCategoryPalette.length;
}

/// A category's own colour, fixed by where it sits in the tree: the same
/// category is the same colour on Home, on Analysis, on the category screen and
/// in both themes.
Color categoryColor(String id) => kCategoryPalette[_categorySlot(id)];

/// The colours for the categories drawn together in one bar.
///
/// Two categories can want the same slot - a sub-category is placed by its id,
/// and the "other" bucket by an empty one - and two identical slices read as one
/// colour split in two. The first keeps its own slot; the next takes the first
/// free one after it. The result is stable for the same set, and the bar and the
/// rows under it are drawn from this one map, so they always agree.
Map<String, Color> categoryColors(Iterable<String> ids) {
  final Map<String, Color> out = <String, Color>{};
  final Set<int> taken = <int>{};
  for (final String id in ids) {
    if (out.containsKey(id)) continue;
    final int want = _categorySlot(id);
    int slot = want;
    for (int step = 0; step < kCategoryPalette.length; step++) {
      final int at = (want + step) % kCategoryPalette.length;
      if (!taken.contains(at)) {
        slot = at;
        break;
      }
    }
    taken.add(slot);
    out[id] = kCategoryPalette[slot];
  }
  return out;
}
