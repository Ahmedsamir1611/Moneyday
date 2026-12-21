import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/format.dart';

/// The eye in the header: one switch that takes every figure off the screen
/// without moving the layout, and puts it back.
///
/// It is a display setting and nothing else. It is stored on this device only
/// and never sent to the account, because it says how a screen is drawn, not
/// anything about the money. A number that has to be *used* - a field he is
/// editing, an export, a payment - reads [formatMoneyRaw] and is never masked.
class FiguresPrivacy {
  FiguresPrivacy._();

  static const String _key = 'ui.figuresHidden';

  /// What the header and the screens listen to. The format flag is set with it
  /// so a widget that repaints reads the same answer the switch shows.
  static final ValueNotifier<bool> hidden = ValueNotifier<bool>(false);

  static bool get isHidden => hidden.value;

  /// Reads the stored setting once at startup. A failure leaves the figures
  /// showing: a privacy switch that fails closed would leave a man with a
  /// screen of dots and no way to tell whether his money is there.
  static Future<void> load() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final bool v = prefs.getBool(_key) ?? false;
      hidden.value = v;
      kFiguresHidden = v;
    } catch (_) {
      hidden.value = false;
      kFiguresHidden = false;
    }
  }

  static Future<void> set(bool value) async {
    hidden.value = value;
    kFiguresHidden = value;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_key, value);
    } catch (_) {
      // The screen is already right; only the next launch loses the choice.
    }
  }

  static Future<void> toggle() => set(!hidden.value);

  /// For a test: no storage, no listener, just the state.
  @visibleForTesting
  static void setForTest(bool value) {
    hidden.value = value;
    kFiguresHidden = value;
  }
}
