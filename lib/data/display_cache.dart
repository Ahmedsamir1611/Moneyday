/// The last thing the account said, kept on the phone for the first frame.
///
/// A signed-in phone writes nothing of his to the disk: the account is the
/// store, and that rule does not change here. What this holds is a **copy of
/// what the account already sent**, painted while the account is asked again.
///
/// It is display only, and it is built so it can never be anything else:
///
/// * Nothing reads it into the ledger the sync engine pushes. The engine's
///   ledger still starts empty on a launch, exactly as before, so a row that
///   exists only here has no path to the server.
/// * It is keyed by the account that pulled it. A phone whose account does not
///   match draws no rows at all, not even for one frame - the skeleton is the
///   honest state there.
/// * It is cleared on sign-out and when another account opens, so the next
///   person on the phone never sees it.
/// * It is thrown away after [maxAge] days: a week-old picture of an account is
///   not worth drawing, and a stale one reads as today's money.
///
/// The moment the account answers, its rows replace these and the copy is
/// written again from what it sent.
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'prefs_view.dart';
import 'secure.dart';

/// The first-frame copy of the last projection.
class DisplayCache {
  /// Bumped when the stored shape changes: a copy written by another shape is
  /// dropped rather than guessed at.
  static const int schema = 1;

  static const String kPrefix = 'moneyday.display.v1.';
  static const String kMeta = 'moneyday.display.v1.meta';

  /// A copy older than this is not shown at all.
  static const Duration maxAge = Duration(days: 7);

  /// The tables kept, in the shape the document uses, so the same reader builds
  /// the model from either.
  static const List<String> tables = <String>[
    'settings',
    'entries',
    'accounts',
    'categories',
    'budgets',
    'goals',
    'bills',
  ];

  static String keyOf(String table) => '$kPrefix$table';

  /// Every key this copy writes. Sign-out and an account switch use it to take
  /// the whole thing off the phone.
  static List<String> get allKeys => <String>[
    kMeta,
    sealedOf(kMeta),
    for (final String table in tables) ...<String>[
      keyOf(table),
      sealedOf(keyOf(table)),
    ],
  ];

  /// The sealed copy of a stored value. The plaintext is removed as soon as the
  /// sealed copy is written: unlike the ledger, this copy is not the record - it
  /// is a picture of what the server already has, so there is nothing to lose by
  /// not keeping a readable second version of it.
  static String sealedOf(String key) => SecureMigration.sealedOf(key);

  /// The value stored for [key]: the sealed copy when there is one, otherwise
  /// the plaintext an older build wrote.
  static String? _stored(PrefsView prefs, String key) {
    final String? sealed = prefs.getString(sealedOf(key));
    if (sealed != null && sealed.isNotEmpty) return sealed;
    return prefs.getString(key);
  }

  /// Writes the projection down for the next launch. Called only after the
  /// account has answered, never before: what is stored is always something the
  /// server sent.
  static Future<void> save(
    SharedPreferences prefs, {
    required String owner,
    required MoneyData data,
  }) async {
    final String who = owner.trim().toLowerCase();
    if (who.isEmpty) return;
    Future<void> put(String key, String value) async {
      final String? sealed = await Secure.seal(who, value);
      if (sealed == null) {
        // The phone cannot seal right now. Writing his rows in the clear to keep
        // the first frame warm is the wrong trade: the next launch draws the
        // skeleton for a second instead.
        await prefs.remove(key);
        await prefs.remove(sealedOf(key));
        return;
      }
      await prefs.setString(sealedOf(key), sealed);
      await prefs.remove(key);
    }

    await put(keyOf('settings'), jsonEncode(data.settings.toJson()));
    await put(
      keyOf('entries'),
      jsonEncode(<Map<String, dynamic>>[
        for (final Entry e in data.entries) e.toJson(),
      ]),
    );
    await put(
      keyOf('accounts'),
      jsonEncode(<Map<String, dynamic>>[
        for (final Account a in data.accounts) a.toJson(),
      ]),
    );
    await put(
      keyOf('categories'),
      jsonEncode(<Map<String, dynamic>>[
        for (final Category c in data.categories) c.toJson(),
      ]),
    );
    await put(keyOf('budgets'), jsonEncode(data.budgets));
    await put(
      keyOf('goals'),
      jsonEncode(<Map<String, dynamic>>[for (final Goal g in data.goals) g.toJson()]),
    );
    await put(
      keyOf('bills'),
      jsonEncode(<Map<String, dynamic>>[for (final Bill b in data.bills) b.toJson()]),
    );
    await put(
      kMeta,
      jsonEncode(<String, dynamic>{
        'schema': schema,
        'owner': who,
        'savedAt': DateTime.now().millisecondsSinceEpoch,
      }),
    );
  }

  /// The copy for this account, or null when there is none, it belongs to
  /// somebody else, it was written by another shape, or it is too old.
  ///
  /// Null means "draw the shape", which is the honest state for a phone that
  /// has never pulled anything.
  static Future<Map<String, dynamic>?> read(
    PrefsView prefs, {
    required String owner,
  }) async {
    final String who = owner.trim().toLowerCase();
    if (who.isEmpty) return null;
    final String? storedMeta = _stored(prefs, kMeta);
    if (storedMeta == null || storedMeta.isEmpty) return null;
    final SecureValue opened = await Secure.open(who, storedMeta);
    if (opened.locked) return null;
    final String meta = opened.text;
    try {
      final dynamic m = jsonDecode(meta);
      if (m is! Map) return null;
      if ((m['schema'] as num?)?.toInt() != schema) return null;
      if ('${m['owner'] ?? ''}'.trim().toLowerCase() != who) return null;
      final int savedAt = (m['savedAt'] as num?)?.toInt() ?? 0;
      if (savedAt <= 0) return null;
      final Duration age = DateTime.now().difference(
        DateTime.fromMillisecondsSinceEpoch(savedAt),
      );
      if (age > maxAge) return null;
    } catch (_) {
      return null;
    }
    final Map<String, dynamic> raw = <String, dynamic>{};
    bool any = false;
    for (final String table in tables) {
      final SecureValue value = await Secure.open(
        who,
        _stored(prefs, keyOf(table)),
      );
      // A table that cannot be opened is not a table with no rows: this copy is
      // only a picture for the first frame, so the honest answer is the
      // skeleton, not a half-drawn account.
      if (value.locked) return null;
      final dynamic decoded = _decode(value.text);
      raw[table] = decoded;
      if (decoded != null) any = true;
    }
    return any ? raw : null;
  }

  /// Puts a copy written by the build before the lock under it, once.
  ///
  /// The values are a picture, not the record: sealing them costs nothing and
  /// the plaintext goes as soon as the sealed copy reads back the same. A phone
  /// that cannot seal keeps the copy readable, which is what the older build
  /// left and what the next launch seals.
  static Future<void> secure(
    SharedPreferences prefs, {
    required String owner,
  }) async {
    final String who = owner.trim().toLowerCase();
    if (who.isEmpty) return;
    final bool works = await Secure.selfTest(who);
    if (!works) return;
    await SecureMigration(
      prefs: prefs,
      account: who,
      keys: <String>[kMeta, for (final String table in tables) keyOf(table)],
    ).run();
  }

  /// Takes the copy off the phone. Called on sign-out and whenever another
  /// account opens, so nothing of the last one is left to be drawn.
  static Future<void> clear(SharedPreferences prefs) async {
    for (final String key in allKeys) {
      await prefs.remove(key);
    }
  }

  static dynamic _decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return jsonDecode(raw);
    } catch (_) {
      return null;
    }
  }
}
