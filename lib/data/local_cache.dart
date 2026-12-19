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
    kWatermarks,
    kOutbox,
    for (final String table in tables) keyOf(table),
  ];

  /// Read the cache into a ledger. A table that cannot be read is left empty:
  /// half a cache is worth more than none, and the pull will fill it.
  static Ledger load(SharedPreferences prefs) {
    final Ledger ledger = Ledger();
    if (prefs.getInt(kSchema) != schema) return ledger;
    for (final String table in tables) {
      final String? raw = prefs.getString(keyOf(table));
      if (raw == null || raw.isEmpty) continue;
      try {
        final dynamic decoded = jsonDecode(raw);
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
    final String? pending = prefs.getString(kOutbox);
    if (pending != null && pending.isNotEmpty) {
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
    return ledger;
  }

  /// Write the ledger back. Only the tables that hold something are written, so
  /// an empty table costs no key and no bytes.
  static Future<void> save(SharedPreferences prefs, Ledger ledger) async {
    await prefs.setInt(kSchema, schema);
    for (final String table in tables) {
      final List<Row> rows = ledger.visible(table);
      if (rows.isEmpty) {
        await prefs.remove(keyOf(table));
        continue;
      }
      await prefs.setString(keyOf(table), jsonEncode(rows));
    }
    if (ledger.outbox.isEmpty) {
      await prefs.remove(kOutbox);
    } else {
      await prefs.setString(
        kOutbox,
        jsonEncode(<Row>[for (final SyncOp op in ledger.outbox) op.toJson()]),
      );
    }
  }

  /// Forget everything, for a sign-out or a wipe. The outbox is the engine's,
  /// not the cache's, and is cleared by the same caller.
  static Future<void> clear(SharedPreferences prefs) async {
    for (final String table in tables) {
      await prefs.remove(keyOf(table));
    }
    await prefs.remove(kWatermarks);
    await prefs.remove(kSchema);
    await prefs.remove(kOutbox);
  }

  /// How far each table has been pulled, as the server's `updated_at` string.
  static Map<String, String> watermarks(SharedPreferences prefs) {
    final String? raw = prefs.getString(kWatermarks);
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
