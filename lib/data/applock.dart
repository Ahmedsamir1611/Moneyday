import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:shared_preferences/shared_preferences.dart';

/// The app's own lock: a passcode he sets on this device, with the phone's
/// fingerprint or face offered on top of it when the device has one.
///
/// The lock belongs to the phone, not to the account. It is the same lock in
/// guest mode, because guest data is on this device and is still his. Nothing
/// here is sent anywhere: the passcode is kept as a salted hash in the app's
/// own storage, and there is no server that could reset it.
class AppLock extends ChangeNotifier {
  static const String kKey = 'money-tracker.lock.v1';

  bool on = false;
  bool bio = false;
  bool loaded = false;

  /// Whether the app is open right now. True until a passcode is set, and set
  /// false again when the app comes back after the grace period.
  bool unlocked = true;

  String _salt = '';
  String _hash = '';

  Future<void> load() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(kKey);
      if (raw != null && raw.isNotEmpty) {
        final dynamic m = jsonDecode(raw);
        if (m is Map<String, dynamic>) {
          on = m['on'] == true;
          bio = m['bio'] == true;
          _salt = (m['salt'] as String?) ?? '';
          _hash = (m['hash'] as String?) ?? '';
          if (on && _hash.isEmpty) on = false;
        }
      }
    } catch (_) {
      // A damaged record locks nothing rather than locking him out.
      on = false;
      bio = false;
    }
    // A locked app starts locked.
    unlocked = !on;
    loaded = true;
    notifyListeners();
  }

  String _digest(String code, String salt) {
    return sha256.convert(utf8.encode('$salt:$code')).toString();
  }

  /// Turns the lock on with [code]. The salt is new every time, so the stored
  /// hash cannot be compared with one from an older passcode.
  Future<void> setPasscode(String code, {bool withBio = false}) async {
    final String salt = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    _salt = salt;
    _hash = _digest(code, salt);
    on = true;
    bio = withBio;
    unlocked = true;
    await _save();
  }

  bool verify(String code) => on && _hash.isNotEmpty && _digest(code, _salt) == _hash;

  Future<void> setBio(bool value) async {
    bio = value && on;
    await _save();
  }

  Future<void> disable() async {
    on = false;
    bio = false;
    _hash = '';
    _salt = '';
    unlocked = true;
    await _save();
  }

  Future<void> _save() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(kKey, jsonEncode(<String, dynamic>{'on': on, 'bio': bio, 'salt': _salt, 'hash': _hash}));
    notifyListeners();
  }

  void markUnlocked() {
    if (!unlocked) {
      unlocked = true;
      notifyListeners();
    }
  }

  void lockNow() {
    if (!on || !unlocked) return;
    unlocked = false;
    notifyListeners();
  }

  /// The app locks the instant it leaves the screen. No timer, no grace: the
  /// moment it is out of his hand it is covered.
  void onPaused() {
    lockNow();
  }
}

/// The one lock this app runs on.
final AppLock appLock = AppLock();
