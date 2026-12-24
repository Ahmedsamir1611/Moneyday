/// The ledger on the device, so the app opens on his own data with no network.
///
/// The client spec's shape: the same collections the ledger holds, one key per
/// table, plus a schema number and the watermark each table was pulled to. It
/// is a cache of rows, not a second model - nothing is interpreted here, so a
/// row the database will accept is a row this file can hold.
///
/// It is deliberately separate from the document keys (`money-tracker.*`): the
/// two are different worlds, and the one-time upgrade deletes the old keys
/// rather than letting them travel up.
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'ledger.dart';
import 'secure.dart';

/// What reading the cache gave: the rows, and whether anything on the phone was
/// sealed and could not be opened.
///
/// The flag exists so a locked phone can say so. An unreadable table is never
/// turned into an empty one, and a caller that only wants the rows still gets
/// every row it could read.
class CacheRead {
  const CacheRead(this.ledger, {this.locked = false});

  final Ledger ledger;

  /// True when at least one value on the phone is sealed and this account's key
  /// could not open it. Nothing was deleted to get here.
  final bool locked;
}

class LocalCache {
  /// Bumped when the stored shape changes. A cache written under another schema
  /// is discarded rather than guessed at: it is a cache, and a pull rebuilds it.
  static const int schema = 2;

  static const String kSchema = 'moneyday.v2.schema';
  static const String kUpgraded = 'moneyday.v2.upgraded';
  static const String kWatermarks = 'moneyday.v2.watermarks';

  /// Writes that have not reached the server yet. They live here so a change
  /// made on the phone survives the process: an outbox in memory dies with the
  /// app, and a write that dies with the app is a write that never happened
  /// while the screen said it was saved.
  static const String kOutbox = 'moneyday.v2.outbox';

  /// The tables this cache holds, in the order a pull fills them.
  static const List<String> tables = <String>[
    'profiles',
    'accounts',
    'categories',
    'bills',
    'bill_periods',
    'entries',
    'budgets',
    'goals',
  ];

  static String keyOf(String table) => 'moneyday.v2.$table';

  /// The sealed copy of a stored value. The plaintext key stays beside it until
  /// the sealed copy has been opened and compared, and the migration removes it
  /// only then.
  static String sealedOf(String key) => SecureMigration.sealedOf(key);

  /// Whether the one-time move under the lock has finished on this phone.
  static const String kSealed = 'moneyday.v2.sealed';

  /// True when the cache holds at least one row. The schema number and the
  /// watermarks are not rows: a phone that once synced has both and may hold
  /// nothing at all, and treating that as "another account's data" made the
  /// sign-in set aside an empty cache and never finish opening.
  static bool hasRows(SharedPreferences prefs) {
    for (final String table in tables) {
      final String? raw = prefs.getString(keyOf(table));
      if (raw == null || raw.isEmpty || raw == '[]') continue;
      return true;
    }
    return false;
  }

  /// Every key this cache writes. Switching accounts uses it to set a phone's
  /// cache aside whole: the rows here belong to the account that pulled them,
  /// and a second account reading them is the defect this list exists for.
  static List<String> get allKeys => <String>[
    kSchema,
    kUpgraded,
    kSealed,
    kWatermarks,
    sealedOf(kWatermarks),
    kOutbox,
    sealedOf(kOutbox),
    for (final String table in tables) ...<String>[
      keyOf(table),
      sealedOf(keyOf(table)),
    ],
  ];

  /// Read the cache into a ledger. A table that cannot be read is left empty:
  /// half a cache is worth more than none, and the pull will fill it - except a
  /// table that is sealed and cannot be opened, which is reported as locked and
  /// left on disk exactly as it is.
  static Future<CacheRead> load(
    SharedPreferences prefs, {
    String account = '',
  }) async {
    final Ledger ledger = Ledger();
    bool locked = false;
    if (prefs.getInt(kSchema) != schema) return CacheRead(Ledger());
    for (final String table in tables) {
      final SecureValue opened = await _read(prefs, keyOf(table), account);
      if (opened.locked) {
        // With no account there is no key to ask for: a sealed copy that will
        // not open belongs to whoever was signed in before, and a phone that is
        // signed out draws nothing of it. That is not this phone being locked,
        // and it must not be reported as one.
        if (_guest(account)) continue;
        locked = true;
        continue;
      }
      try {
        final dynamic decoded = jsonDecode(opened.text);
        if (decoded is! List) continue;
        for (final dynamic item in decoded) {
          if (item is Map) {
            ledger.put(table, Map<String, dynamic>.from(item));
          }
        }
      } catch (_) {
        // A table this build cannot read is dropped, not guessed at.
        continue;
      }
    }
    final SecureValue openedPending = await _read(prefs, kOutbox, account);
    if (!(openedPending.locked && _guest(account))) {
      if (openedPending.locked) locked = true;
      final String pending = openedPending.text;
      try {
        final dynamic decoded = jsonDecode(pending);
        if (decoded is List) {
          for (final dynamic item in decoded) {
            if (item is Map) {
              ledger.outbox.add(
                SyncOp.fromJson(Map<String, dynamic>.from(item)),
              );
            }
          }
        }
      } catch (_) {
        // An outbox this build cannot read is dropped rather than replayed
        // wrongly; the rows themselves are still on the phone.
      }
    }
    return CacheRead(ledger, locked: locked);
  }

  /// Read one value: the sealed copy when it opens, the plaintext sibling when
  /// the sealed one does not.
  ///
  /// The fallback cannot show older rows than the sealed copy would. A plaintext
  /// sibling only survives beside a sealed copy in two states: the migration
  /// sealed the value and stopped before it could verify and delete the
  /// plaintext, in which case the two hold the same rows; or a save could not
  /// seal and wrote the plaintext beside an older sealed copy, in which case the
  /// plaintext is the newer of the two. Every save that seals deletes the
  /// plaintext, so a plaintext never outlives the rows it would hide.
  static Future<SecureValue> _read(
    SharedPreferences prefs,
    String key,
    String account,
  ) async {
    final String? sealed = prefs.getString(sealedOf(key));
    final String? plain = prefs.getString(key);
    if (sealed != null && sealed.isNotEmpty) {
      final SecureValue opened = await Secure.open(account, sealed);
      if (!opened.locked) return opened;
      if (plain != null && plain.isNotEmpty) {
        final SecureValue older = await Secure.open(account, plain);
        if (!older.locked) return older;
      }
      return opened;
    }
    return Secure.open(account, plain);
  }

  /// Whether this read has no account behind it. A signed-out phone has no key
  /// to open an account's copy with, and that is not the same as locked.
  static bool _guest(String account) => account.trim().isEmpty;

  /// Write the ledger back. Only the tables that hold something are written, so
  /// an empty table costs no key and no bytes.
  ///
  /// The outbox goes down FIRST, and that order is the whole of it. A save is a
  /// run of separate writes and the process can die in the middle of it; these
  /// are the two halves that must not come apart the wrong way round. Writing
  /// the rows first leaves a phone that was killed here holding a row the
  /// account has never heard of and no operation to send it: the row shows on
  /// every screen as saved and never leaves the device, which is exactly the
  /// shape of the rows that disappeared on him. With the operation down first,
  /// the worst a kill can leave is an operation whose row is not in the cache
  /// yet, and that one heals itself: the operation carries the whole row, so
  /// the next launch sends it and the pull brings it back.
  static Future<void> save(
    SharedPreferences prefs,
    Ledger ledger, {
    String account = '',
  }) async {
    await prefs.setInt(kSchema, schema);
    if (ledger.outbox.isEmpty) {
      await prefs.remove(kOutbox);
      await prefs.remove(sealedOf(kOutbox));
    } else {
      await _write(
        prefs,
        kOutbox,
        jsonEncode(<Row>[for (final SyncOp op in ledger.outbox) op.toJson()]),
        account,
      );
    }
    for (final String table in tables) {
      final List<Row> rows = ledger.visible(table);
      if (rows.isEmpty) {
        await prefs.remove(keyOf(table));
        await prefs.remove(sealedOf(keyOf(table)));
        continue;
      }
      await _write(prefs, keyOf(table), jsonEncode(rows), account);
    }
  }

  /// Write one value under the lock. A value that cannot be sealed is written
  /// in plaintext rather than dropped: losing his row to protect a key would be
  /// the worse trade, and the next save tries the lock again.
  static Future<void> _write(
    SharedPreferences prefs,
    String key,
    String value,
    String account,
  ) async {
    final String? sealed = await Secure.seal(account, value);
    if (sealed == null) {
      await prefs.setString(key, value);
      return;
    }
    await prefs.setString(sealedOf(key), sealed);
    await prefs.remove(key);
  }

  /// Put the rows that are already on the phone under the lock, once. Safe to
  /// call on every launch: it does nothing after the first success, and a run
  /// that could not finish leaves every value readable and is tried again.
  static Future<CacheRead> secure(
    SharedPreferences prefs, {
    String account = '',
  }) async {
    if (prefs.getBool(kSealed) == true) return load(prefs, account: account);
    // A phone that is signed out has no account to seal under, and the entries
    // it adds stay in the clear - which is what the privacy page tells him.
    if (_guest(account)) return load(prefs, account: account);
    final bool works = await Secure.selfTest(account);
    if (!works) {
      // The phone cannot seal anything right now. Nothing is touched and the
      // cache is read exactly as it is.
      return load(prefs, account: account);
    }
    final List<String> failed = await SecureMigration(
      prefs: prefs,
      account: account,
      // The watermarks are not sealed: they are pull cursors, they carry none
      // of his rows, and the reader that uses them is synchronous.
      keys: <String>[
        for (final String table in tables) keyOf(table),
        kOutbox,
      ],
    ).run();
    if (failed.isEmpty) await prefs.setBool(kSealed, true);
    return load(prefs, account: account);
  }

  /// Forget everything, for a sign-out or a wipe. The outbox is the engine's,
  /// not the cache's, and is cleared by the same caller.
  static Future<void> clear(SharedPreferences prefs) async {
    for (final String table in tables) {
      await prefs.remove(keyOf(table));
      await prefs.remove(sealedOf(keyOf(table)));
    }
    await prefs.remove(kWatermarks);
    await prefs.remove(sealedOf(kWatermarks));
    await prefs.remove(kSchema);
    await prefs.remove(kOutbox);
    await prefs.remove(sealedOf(kOutbox));
    await prefs.remove(kSealed);
  }

  /// How far each table has been pulled, as the server's `updated_at` string.
  static Map<String, String> watermarks(
    SharedPreferences prefs, {
    String? opened,
  }) {
    // The watermarks are pull cursors, never sealed: they carry no row.
    final String? raw = opened ?? prefs.getString(kWatermarks);
    if (raw == null || raw.isEmpty) return <String, String>{};
    try {
      final dynamic decoded = jsonDecode(raw);
      if (decoded is Map) {
        return <String, String>{
          for (final MapEntry<dynamic, dynamic> e in decoded.entries)
            '${e.key}': '${e.value}',
        };
      }
    } catch (_) {
      // Unreadable watermarks are the same as none: the next pull reads more.
    }
    return <String, String>{};
  }

  static Future<void> setWatermark(
    SharedPreferences prefs,
    String table,
    String cursor,
  ) async {
    final Map<String, String> marks = watermarks(prefs);
    marks[table] = cursor;
    await prefs.setString(kWatermarks, jsonEncode(marks));
  }

  /// True once the document build's keys have been dealt with on this device.
  static bool upgraded(SharedPreferences prefs) =>
      prefs.getBool(kUpgraded) == true;

  /// The one-time upgrade: the old document keys are deleted, once, and a flag
  /// says so. His data on the server is gone; the old cache must never travel
  /// up, so it is removed rather than migrated.
  static Future<int> upgradeFromDocument(SharedPreferences prefs) async {
    if (prefs.getBool(kUpgraded) == true) return 0;
    int removed = 0;
    for (final String key in prefs.getKeys().toList()) {
      if (!key.startsWith('money-tracker.')) continue;
      await prefs.remove(key);
      removed++;
    }
    await prefs.setBool(kUpgraded, true);
    return removed;
  }
}
