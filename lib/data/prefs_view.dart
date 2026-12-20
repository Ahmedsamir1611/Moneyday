/// Reading the phone's saved values without waiting for the plugin.
///
/// `SharedPreferences.getInstance()` reads the whole preferences file and
/// hands every key over the channel. On this app that file also holds the
/// ledger, so the first call costs tens of milliseconds on the launch path -
/// and it is on the launch path only because the theme, the language and the
/// session have to be known before the first frame.
///
/// The phone can read that file itself, on a background thread, while the
/// engine is still coming up. This is the seam: the same reads against either
/// the plugin or the values the phone already handed over.
library;

import 'package:shared_preferences/shared_preferences.dart';

/// The three reads the launch path makes.
abstract class PrefsView {
  String? getString(String key);
  bool? getBool(String key);
  int? getInt(String key);
}

/// The plugin, as it always was.
class LivePrefs implements PrefsView {
  LivePrefs(this._prefs);

  final SharedPreferences _prefs;

  @override
  String? getString(String key) => _prefs.getString(key);

  @override
  bool? getBool(String key) => _prefs.getBool(key);

  @override
  int? getInt(String key) => _prefs.getInt(key);
}

/// The values the phone read before the engine was up.
///
/// shared_preferences stores every key under a `flutter.` prefix on the phone;
/// the keys are written the way the app names them, so the prefix is added
/// here and the unprefixed name is accepted too.
class MapPrefs implements PrefsView {
  MapPrefs(Map<String, Object?> values) : _values = values;

  final Map<String, Object?> _values;

  static const String prefix = 'flutter.';

  Object? _raw(String key) => _values['$prefix$key'] ?? _values[key];

  @override
  String? getString(String key) {
    final Object? v = _raw(key);
    return v is String ? v : null;
  }

  @override
  bool? getBool(String key) {
    final Object? v = _raw(key);
    return v is bool ? v : null;
  }

  @override
  int? getInt(String key) {
    final Object? v = _raw(key);
    return v is num ? v.toInt() : null;
  }
}
