/// The ledger on the phone, sealed.
///
/// His rows live in SharedPreferences, which is a plain file on the device. This
/// is the Dart half of the lock: every value written by this build goes through
/// the phone's own key (an AES key in the Android Keystore, see SecureVault.kt),
/// and every value read says which of three things it is - plaintext from an
/// older build, sealed and opened, or sealed and unreadable.
///
/// The third one is the reason this file exists as its own layer. A value that
/// cannot be opened must never read as an empty table, and must never be
/// overwritten: a phone whose key is gone has not lost his rows, it just cannot
/// open them, and the difference is the whole point.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart' show MethodChannel;
import 'package:shared_preferences/shared_preferences.dart';

/// What one stored value turned out to be.
enum SecureState {
  /// Written by a build before the lock existed. Readable, not yet sealed.
  plain,

  /// Sealed with this account's key and opened.
  sealed,

  /// Sealed, and this phone cannot open it. The bytes are still on disk and
  /// must be left exactly as they are.
  locked,
}

class SecureValue {
  const SecureValue(this.text, this.state);

  /// What the app may use. Empty when [state] is locked - and the caller must
  /// say so rather than treat it as a table with no rows.
  final String text;
  final SecureState state;

  bool get locked => state == SecureState.locked;
}

/// The lock itself, over the phone's Keystore.
class Secure {
  static const String prefix = 'v1:';

  /// Whether the lock is in use in this run. The app turns it on at startup,
  /// before the store opens; a test that has not turned it on gets the plaintext
  /// path, which is what a widget test can actually run (a platform channel
  /// awaited inside a test's fake clock never answers, and every screen test
  /// that opens the store would hang on it).
  static bool enabled = false;

  static void enable() => enabled = true;

  static const MethodChannel _channel = MethodChannel('moneyday/secure');

  /// The four calls, replaceable so a test can run the whole read and write
  /// path without a phone. App code never sets these.
  @visibleForTesting
  static Future<String?> Function(String account, String plain)? testSeal;
  @visibleForTesting
  static Future<String?> Function(String account, String value)? testOpen;
  @visibleForTesting
  static Future<bool> Function(String account)? testSelfTest;
  @visibleForTesting
  static Future<bool> Function(String account)? testHasKey;

  @visibleForTesting
  static void resetForTest() {
    testSeal = null;
    testOpen = null;
    testSelfTest = null;
    testHasKey = null;
  }

  /// Whether the lock works on this phone right now: a known string in, the
  /// same string out. Asked once at startup, before anything is migrated.
  static Future<bool> selfTest(String account) async {
    if (!enabled) return false;
    final Future<bool> Function(String)? fake = testSelfTest;
    if (fake != null) return fake(account);
    try {
      return (await _channel.invokeMethod<bool>('selfTest', <String, Object?>{
            'account': account,
          })) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Whether this account already has a key. False with sealed values on disk
  /// is the locked state.
  static Future<bool> hasKey(String account) async {
    if (!enabled) return false;
    final Future<bool> Function(String)? fake = testHasKey;
    if (fake != null) return fake(account);
    try {
      return (await _channel.invokeMethod<bool>('hasKey', <String, Object?>{
            'account': account,
          })) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Seal a value. Null means the phone could not make or use a key, and the
  /// caller must leave the plaintext where it is.
  static Future<String?> seal(String account, String plain) async {
    if (!enabled) return null;
    final Future<String?> Function(String, String)? fake = testSeal;
    if (fake != null) return fake(account, plain);
    try {
      return await _channel.invokeMethod<String>('seal', <String, Object?>{
        'account': account,
        'value': plain,
      });
    } catch (_) {
      return null;
    }
  }

  /// Read one stored value, whatever it is.
  static Future<SecureValue> open(String account, String? raw) async {
    if (raw == null || raw.isEmpty) return const SecureValue('', SecureState.plain);
    if (!enabled) {
      // The lock is off in this run, so a sealed value is one this build cannot
      // open - reported as locked, never as an empty table.
      return raw.startsWith(prefix)
          ? const SecureValue('', SecureState.locked)
          : SecureValue(raw, SecureState.plain);
    }
    if (!raw.startsWith(prefix)) {
      // Written before the lock existed. Readable, and the migration will seal
      // it once the lock has proved itself.
      return SecureValue(raw, SecureState.plain);
    }
    final Future<String?> Function(String, String)? fake = testOpen;
    String? text;
    if (fake != null) {
      text = await fake(account, raw);
    } else {
      try {
        text = await _channel.invokeMethod<String>('open', <String, Object?>{
          'account': account,
          'value': raw,
        });
      } catch (_) {
        text = null;
      }
    }
    if (text == null) return const SecureValue('', SecureState.locked);
    return SecureValue(text, SecureState.sealed);
  }
}

/// Moving the rows that are already on the phone under the lock.
///
/// The order is the whole safety of it: the sealed copy is written first, it is
/// opened again and compared with what is still in plaintext - every row, in
/// order, the outbox included - and only a match deletes the plaintext. A
/// failure at any step leaves the phone exactly as it was, readable by the old
/// path, with nothing deleted.
class SecureMigration {
  SecureMigration({
    required this.prefs,
    required this.account,
    required this.keys,
  });

  final SharedPreferences prefs;
  final String account;

  /// Every key whose value is JSON: the tables, the outbox, the watermarks.
  final List<String> keys;

  /// The sealed copy of [key]. The plaintext stays where it is until the
  /// comparison below has matched.
  static String sealedOf(String key) => '$key.sealed';

  /// Seal everything that is still plaintext. Returns the keys that could not
  /// be sealed, which are left untouched.
  Future<List<String>> run() async {
    final List<String> failed = <String>[];
    for (final String key in keys) {
      final String? plain = prefs.getString(key);
      if (plain == null || plain.isEmpty) continue;
      if (prefs.getString(sealedOf(key)) != null) {
        // Already sealed on an earlier run; the plaintext is only still here
        // because that run stopped before it could delete it.
        if (await _matches(key, plain)) {
          await prefs.remove(key);
        } else {
          failed.add(key);
        }
        continue;
      }
      final String? sealed = await Secure.seal(account, plain);
      if (sealed == null) {
        failed.add(key);
        continue;
      }
      await prefs.setString(sealedOf(key), sealed);
      if (!await _matches(key, plain)) {
        // The sealed copy does not read back as the rows that are still here.
        // Leave both: the plaintext is what the app can still use.
        failed.add(key);
        continue;
      }
      await prefs.remove(key);
    }
    return failed;
  }

  /// Whether the sealed copy opens to exactly the value that is still in
  /// plaintext - same rows, same order, same everything.
  Future<bool> _matches(String key, String plain) async {
    final String? sealed = prefs.getString(sealedOf(key));
    if (sealed == null) return false;
    final SecureValue opened = await Secure.open(account, sealed);
    if (opened.locked) return false;
    return _same(opened.text, plain);
  }

  /// Row-by-row, in order. Two JSON documents that decode to the same thing are
  /// the same data even if the encoder spaced them differently.
  static bool _same(String a, String b) {
    if (a == b) return true;
    try {
      return jsonEncode(jsonDecode(a)) == jsonEncode(jsonDecode(b));
    } catch (_) {
      return false;
    }
  }
}
