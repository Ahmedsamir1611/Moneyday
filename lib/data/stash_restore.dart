/// Putting back a copy the phone set aside, for the account that owns it.
///
/// When a different account opens on a phone, the first one's ledger is kept
/// whole under `money-tracker.stash.v1.<address>.<stamp>` instead of being
/// deleted. This is the way back: the copies are listed and restored only for
/// the address signed in now, and nothing belonging to another address is ever
/// shown or touched - that is the same leak, coming in through the back door.
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'account_scope.dart';
import 'local_cache.dart';

/// One set-aside copy, as the settings screen needs to describe it.
class StashCopy {
  const StashCopy({
    required this.key,
    required this.at,
    required this.accounts,
    required this.entries,
    required this.pendingWrites,
  });

  final String key;
  final DateTime? at;
  final int accounts;
  final int entries;
  final int pendingWrites;

  bool get empty => accounts == 0 && entries == 0 && pendingWrites == 0;
}

/// The address a copy belongs to: everything between the prefix and the last
/// dot. An address holds dots of its own, so the stamp is what follows the last
/// one.
String stashAddressOf(String key) {
  if (!key.startsWith(kStashPrefix)) return '';
  final int dot = key.lastIndexOf('.');
  if (dot <= kStashPrefix.length) return '';
  return key.substring(kStashPrefix.length, dot).trim().toLowerCase();
}

int _rowCount(Map<String, dynamic> held, String table) {
  final Object? raw = held[LocalCache.keyOf(table)];
  if (raw is! String || raw.isEmpty) return 0;
  try {
    final dynamic decoded = jsonDecode(raw);
    return decoded is List ? decoded.length : 0;
  } catch (_) {
    return 0;
  }
}

/// The copy this address may see: the newest one, or none.
///
/// A copy written for another address is not returned at all: it is not hidden
/// in the screen, it is never built. And only one is returned even when the
/// phone holds several for this address - two cards with the same date and the
/// same numbers is not a choice, it is noise. The older copies stay on the
/// phone and expire on their own; they are simply not offered.
List<StashCopy> stashCopiesFor(SharedPreferences prefs, String address) {
  final String mine = address.trim().toLowerCase();
  if (mine.isEmpty) return const <StashCopy>[];
  final List<StashCopy> out = <StashCopy>[];
  for (final String key in prefs.getKeys()) {
    if (!key.startsWith(kStashPrefix)) continue;
    if (stashAddressOf(key) != mine) continue;
    final String? raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) continue;
    Map<String, dynamic> held;
    try {
      final dynamic decoded = jsonDecode(raw);
      if (decoded is! Map) continue;
      held = Map<String, dynamic>.from(decoded);
    } catch (_) {
      continue;
    }
    int pending = 0;
    final Object? ops = held[LocalCache.kOutbox];
    if (ops is String && ops.isNotEmpty) {
      try {
        final dynamic decoded = jsonDecode(ops);
        if (decoded is List) pending = decoded.length;
      } catch (_) {
        pending = 0;
      }
    }
    final StashCopy copy = StashCopy(
      key: key,
      at: stashStampOf(key),
      accounts: _rowCount(held, 'accounts'),
      entries: _rowCount(held, 'entries'),
      pendingWrites: pending,
    );
    if (copy.empty) continue;
    out.add(copy);
  }
  out.sort((StashCopy a, StashCopy b) {
    final DateTime? ta = a.at;
    final DateTime? tb = b.at;
    if (ta == null || tb == null) return b.key.compareTo(a.key);
    return tb.compareTo(ta);
  });
  return out.isEmpty ? out : <StashCopy>[out.first];
}

/// Puts one copy back into the live cache, rows first and the queue with them,
/// so what was waiting to be sent goes to the server instead of sitting on the
/// phone. Returns null when it worked, or a sentence when the copy could not be
/// read or does not belong to [address].
///
/// It merges: a row the phone already holds is kept as it is, and a copy is
/// never written over the live cache.
Future<String?> restoreStash(
  SharedPreferences prefs, {
  required String key,
  required String address,
}) async {
  if (stashAddressOf(key) != address.trim().toLowerCase()) {
    return 'That copy belongs to another account.';
  }
  final String? raw = prefs.getString(key);
  if (raw == null || raw.isEmpty) return 'That copy is not on this phone.';
  Map<String, dynamic> held;
  try {
    final dynamic decoded = jsonDecode(raw);
    if (decoded is! Map) return 'That copy cannot be read.';
    held = Map<String, dynamic>.from(decoded);
  } catch (_) {
    return 'That copy cannot be read.';
  }
  for (final String table in LocalCache.tables) {
    final Object? mine = held[LocalCache.keyOf(table)];
    if (mine is! String || mine.isEmpty) continue;
    List<dynamic> theirs = <dynamic>[];
    try {
      final dynamic decoded = jsonDecode(mine);
      if (decoded is List) theirs = decoded;
    } catch (_) {
      continue;
    }
    if (theirs.isEmpty) continue;
    final List<dynamic> live = <dynamic>[];
    final Set<String> seen = <String>{};
    final String? current = prefs.getString(LocalCache.keyOf(table));
    if (current != null && current.isNotEmpty) {
      try {
        final dynamic decoded = jsonDecode(current);
        if (decoded is List) {
          for (final dynamic row in decoded) {
            live.add(row);
            if (row is Map && row['id'] != null) seen.add('${row['id']}');
          }
        }
      } catch (_) {
        // A live table this build cannot read is replaced by the copy's rows
        // rather than losing both.
      }
    }
    for (final dynamic row in theirs) {
      final String id = row is Map && row['id'] != null ? '${row['id']}' : '';
      if (id.isNotEmpty && seen.contains(id)) continue;
      live.add(row);
    }
    await prefs.setString(LocalCache.keyOf(table), jsonEncode(live));
  }
  // The queue last: an op without its row would be pushed as a row nobody has.
  final Object? ops = held[LocalCache.kOutbox];
  if (ops is String && ops.isNotEmpty && ops != '[]') {
    final List<dynamic> merged = <dynamic>[];
    final Set<String> seen = <String>{};
    final String? current = prefs.getString(LocalCache.kOutbox);
    if (current != null && current.isNotEmpty) {
      try {
        final dynamic decoded = jsonDecode(current);
        if (decoded is List) {
          for (final dynamic op in decoded) {
            merged.add(op);
            if (op is Map && op['id'] != null) seen.add('${op['id']}');
          }
        }
      } catch (_) {
        // Same rule as the tables.
      }
    }
    try {
      final dynamic decoded = jsonDecode(ops);
      if (decoded is List) {
        for (final dynamic op in decoded) {
          final String id = op is Map && op['id'] != null ? '${op['id']}' : '';
          if (id.isNotEmpty && seen.contains(id)) continue;
          merged.add(op);
        }
      }
    } catch (_) {
      return 'The waiting writes in that copy cannot be read.';
    }
    await prefs.setString(LocalCache.kOutbox, jsonEncode(merged));
  }
  await prefs.setInt(LocalCache.kSchema, LocalCache.schema);
  return null;
}
