/// The artwork behind the sign-in screen.
///
/// One widget, one file, so the final background drops in without touching the
/// screen: the sign-in page draws `LoginArtwork` full bleed and knows nothing
/// about what is inside it.
///
/// This widget draws the field only. The composition is drawn by the slot in the
/// sign-in screen, in the layout flow, so it can never collide with the buttons -
/// and so there is exactly one copy of it. When this file drew it too, the two
/// copies sat a few points apart and the Arabic capture showed the artwork
/// twice.
///
/// The two paths below are the files the slot uses:
///
///   assets/brand/login_art_light.png
///   assets/brand/login_art_dark.png
///
/// The files are 2x and 3x of a 330 by 300 point slot, so the slot is drawn at
/// that size and the resolution variant does the rest - no stretching, which
/// would break the composition's ratio. Light stays with light: the dark file's
/// card shadows reach the frame at about 6% alpha, invisible on the dark field
/// and a faint dark rectangle on the light one.
///
/// Whatever arrives must still obey the rules the directions did: true black
/// stays true black in the dark theme, no glow, and nothing important under the
/// status bar inset or the gesture bar.
library;

import 'package:flutter/material.dart';

import 'theme.dart';
import 'tokens.dart';

class LoginArtwork extends StatelessWidget {
  const LoginArtwork({super.key});

  static const String lightAsset = 'assets/brand/login_art_light.png';
  static const String darkAsset = 'assets/brand/login_art_dark.png';

  /// The slot, in logical points: 2x and 3x of this are the files the design
  /// side produced (660x600 and 990x900).
  static const double artWidth = 330;
  static const double artHeight = 300;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        // The field: the page's own colour, flat. In the dark theme that is
        // true black, and it stays true black - his rule, and the reason there
        // is no wash under the artwork. The picture carries its own light.
        ColoredBox(color: p.canvas, child: const SizedBox.expand()),
      ],
    );
  }
}
