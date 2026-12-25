/// Where the signed-in session is kept: sealed by the phone's own key.
///
/// His rows are sealed before they touch the disk (see secure.dart). The
/// session token that opens the account's database was not: the plugin wrote it
/// into SharedPreferences in the clear, in the same folder as the ledger it is
/// supposed to protect. A phone that gave up that file gave up the account.
///
/// This puts the token behind the same lock as everything else. What is stored
/// is the sealed string; what comes back is either opened, or reported as
/// unreadable. Unreadable is never treated as "no session" on disk - the value
/// is left exactly where it is, so a phone whose key comes back gets its
/// session back, and nothing here deletes a token it cannot read.
library;

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'secure.dart';

class SealedSessionStorage extends LocalStorage {
  SealedSessionStorage({this.legacyKey = legacySessionKey});

  /// The key the plugin itself used, in the clear, before this file existed.
  /// Read once, sealed, and removed, so an upgrade neither logs him out nor
  /// leaves a second copy of the token behind.
  final String legacyKey;

  /// Where the sealed session lives.
  static const String sealedKey = 'money-tracker.session.v1';

  /// The plugin's own key on this project: `sb-<project ref>-auth-token`.
  static const String legacySessionKey = 'sb-kgzwyfjllqduttngwheh-auth-token';

  /// The Keystore alias this one value is sealed under. It is not the user's
  /// id: the session has to be readable before anyone knows whose it is.
  static const String account = 'session';

  @override
  Future<void> initialize() async {
    // Nothing to warm up. The preferences file is opened on the first read and
    // the Keystore is one round trip per call.
  }

  @override
  Future<bool> hasAccessToken() async => (await _read()) != null;

  @override
  Future<String?> accessToken() async => _read();

  @override
  Future<void> persistSession(String persistSessionString) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? sealed = await Secure.seal(account, persistSessionString);
    if (sealed == null) {
      // The phone could not make or use its key. Writing the token in the clear
      // would undo the reason this file exists, so the session lives in memory
      // for this run and he signs in again on the next launch.
      return;
    }
    await prefs.setString(sealedKey, sealed);
  }

  @override
  Future<void> removePersistedSession() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(sealedKey);
    await prefs.remove(legacyKey);
  }

  Future<String?> _read() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? sealed = prefs.getString(sealedKey);
    if (sealed != null && sealed.isNotEmpty) {
      final SecureValue value = await Secure.open(account, sealed);
      // A value this build cannot open reads as no session for this run, and
      // stays on disk untouched: the app opens in guest mode, which is what it
      // already does on a phone that has never signed in.
      if (value.locked) return null;
      return value.text.isEmpty ? null : value.text;
    }
    // A session written by a build before this one: plaintext, under the
    // plugin's own key. Seal it now and take the plaintext away.
    final String? plain = prefs.getString(legacyKey);
    if (plain == null || plain.isEmpty) return null;
    final String? sealedNow = await Secure.seal(account, plain);
    if (sealedNow != null) {
      await prefs.setString(sealedKey, sealedNow);
      await prefs.remove(legacyKey);
    }
    return plain;
  }
}
