/// Two-way sync with the account, the way the web app does it.
///
/// The web app pulls, merges what is on the server with what is on the device,
/// then pushes the result with the revision it read, and on a 409 it merges
/// against the newer server copy and pushes again. The Flutter app used to read
/// only, and to replace the phone's ledger with whatever the server had - which
/// is how a sign-in could lose what he typed.
///
/// The rule here is one rule: nothing the device holds is ever dropped by a
/// merge. Where both sides hold a row with the same id, the local copy wins,
/// because it is the one he can see on the screen he just left.
library;

import 'dart:convert';

/// The collections the account stores, as the web app names them locally.
const List<String> kSyncedLists = <String>['entries', 'accounts', 'categories', 'bills', 'goals'];

/// The keys the account's own store uses on the wire. Not the short names: the
/// server keeps exactly these, with the prefix and the version, and drops any
/// key it does not recognise without saying so - which is how a write can
/// answer 200 and store nothing.
const Map<String, String> kServerKeys = <String, String>{
  'accounts': 'money-tracker.accounts.v1',
  'bills': 'money-tracker.bills.v1',
  'budgets': 'money-tracker.budgets.v1',
  'categories': 'money-tracker.categories.v1',
  'entries': 'money-tracker.entries.v1',
  'goals': 'money-tracker.goals.v1',
  'settings': 'money-tracker.settings.v1',
};

/// The short name for a server key, or empty when it is not one of ours.
String shortKeyOf(String serverKey) {
  for (final MapEntry<String, String> e in kServerKeys.entries) {
    if (e.value == serverKey) return e.key;
  }
  return '';
}

/// The total the account refuses above, in characters.
const int kMaxPayloadChars = 4000000;

/// Decodes one server payload: each key is either a JSON string or a map.
Map<String, dynamic> decodePayload(Map<String, dynamic> data) {
  final Map<String, dynamic> out = <String, dynamic>{};
  data.forEach((String rawKey, dynamic v) {
    // The account answers with its own keys; everything here works in the short
    // names the ledger uses, so the prefix is folded away on the way in.
    final String k = shortKeyOf(rawKey).isEmpty ? rawKey : shortKeyOf(rawKey);
    if (v is String) {
      try {
        out[k] = jsonDecode(v);
      } catch (_) {
        // A key this build cannot parse is left out rather than guessed.
      }
    } else {
      out[k] = v;
    }
  });
  return out;
}

/// The union of what is on the device and what is on the server.
///
/// Lists of rows are united by their `id`; a row the device has and the server
/// does not is kept and will be pushed. Maps (budgets, settings) take the
/// device's value for each key it has. A conflict is never resolved by dropping
/// the local side.
Map<String, dynamic> mergePayload(Map<String, dynamic> local, Map<String, dynamic> remote) {
  final Map<String, dynamic> out = <String, dynamic>{};
  final Set<String> keys = <String>{...local.keys, ...remote.keys};
  for (final String k in keys) {
    final dynamic l = local[k];
    final dynamic r = remote[k];
    if (l == null) {
      out[k] = r;
      continue;
    }
    if (r == null) {
      out[k] = l;
      continue;
    }
    if (l is List && r is List) {
      out[k] = _unionRows(l, r);
    } else if (l is Map && r is Map) {
      out[k] = <String, dynamic>{...r.cast<String, dynamic>(), ...l.cast<String, dynamic>()};
    } else {
      out[k] = l;
    }
  }
  return out;
}

/// Rows from both sides, keyed by `id`, the local copy winning on a clash. A row
/// with no id is kept as it is rather than merged into another.
List<dynamic> _unionRows(List<dynamic> local, List<dynamic> remote) {
  final Map<String, dynamic> byId = <String, dynamic>{};
  final List<dynamic> loose = <dynamic>[];
  for (final dynamic row in remote) {
    final String id = _idOf(row);
    if (id.isEmpty) {
      loose.add(row);
    } else {
      byId[id] = row;
    }
  }
  for (final dynamic row in local) {
    final String id = _idOf(row);
    if (id.isEmpty) {
      loose.add(row);
    } else {
      byId[id] = row; // the device's copy wins
    }
  }
  return <dynamic>[...byId.values, ...loose];
}

String _idOf(dynamic row) {
  if (row is Map) {
    final dynamic id = row['id'];
    if (id != null) return '$id';
  }
  return '';
}

/// The payload to send, in the shape the account stores: one JSON string per
/// key, which is what GET hands back.
/// The payload to send, exactly as the account's store expects it: the seven
/// full keys, and every value a JSON string. A value that is not a string is
/// dropped by the server without an error, so this is the shape that decides
/// whether a write is kept at all.
Map<String, dynamic> encodePayload(Map<String, dynamic> merged) {
  final Map<String, dynamic> out = <String, dynamic>{};
  merged.forEach((String k, dynamic v) {
    final String serverKey = kServerKeys[k] ?? (shortKeyOf(k).isEmpty ? k : k);
    out[serverKey] = v is String ? v : jsonEncode(v);
  });
  // All seven go up every time, empty ones included: a key left out of the
  // write is a key the account keeps nothing for, and the next install would
  // have no way to tell that from a list it emptied on purpose.
  for (final MapEntry<String, String> e in kServerKeys.entries) {
    out.putIfAbsent(e.value, () => e.key == 'settings' ? '{}' : '[]');
  }
  return out;
}

/// How many characters the encoded payload is, which is what the account counts
/// against its limit.
int payloadChars(Map<String, dynamic> encoded) {
  int total = 0;
  encoded.forEach((String k, dynamic v) {
    total += k.length + (v is String ? v.length : jsonEncode(v).length);
  });
  return total;
}

/// Whether the merged payload carries anything the server did not already have.
/// A merge that changed nothing is not worth a write.
bool payloadDiffers(Map<String, dynamic> merged, Map<String, dynamic> remote) {
  for (final String k in merged.keys) {
    final dynamic a = merged[k];
    final dynamic b = remote[k];
    if (jsonEncode(a) != jsonEncode(b)) return true;
  }
  for (final String k in remote.keys) {
    if (!merged.containsKey(k)) return true;
  }
  return false;
}
