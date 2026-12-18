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

import 'taxonomy.dart';

/// The collections the account stores, as the web app names them locally.
const List<String> kSyncedLists = <String>[
  'entries',
  'accounts',
  'categories',
  'bills',
  'goals',
];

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
Map<String, dynamic> mergePayload(
  Map<String, dynamic> local,
  Map<String, dynamic> remote, {
  Set<String> settingsChanged = const <String>{},
  Set<String> removedBudgets = const <String>{},
  Set<String> removedCategories = const <String>{},
}) {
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
    if (k == 'categories') {
      out[k] = _mergeCategories(l, r, removed: removedCategories);
      continue;
    }
    if (l is List && r is List) {
      out[k] = _unionRows(
        l,
        r,
        accounts: k == 'entries'
            ? _accountIds(local['accounts'], remote['accounts'])
            : null,
      );
    } else if (l is Map && r is Map) {
      final Map<String, dynamic> both = <String, dynamic>{
        ...r.cast<String, dynamic>(),
        ...l.cast<String, dynamic>(),
      };
      // Budgets are a set of keys he chose: a budget he erased is absent here
      // and still on the account, and the union above would put it back. The
      // erased keys are carried as their own list and dropped here, so a budget
      // he changed on the web in the meantime still survives.
      if (k == 'budgets' && removedBudgets.isNotEmpty) {
        both.removeWhere(
          (String key, dynamic _) => removedBudgets.contains(key),
        );
      }
      if (k == 'settings') {
        // A setting the account already holds belongs to the account unless he
        // changed it on this device. Otherwise a phone that started from
        // defaults silently rewrites his period, his name and his currency.
        for (final String key in r.keys) {
          if (settingsChanged.contains(key)) continue;
          both[key] = (r as Map<String, dynamic>)[key];
        }
      }
      out[k] = both;
    } else {
      out[k] = l;
    }
  }
  return out;
}

/// Every account id on either side, in both row shapes. Used to tell a row that
/// still points at an account from one whose account no longer exists.
Set<String> _accountIds(dynamic local, dynamic remote) {
  final Set<String> ids = <String>{};
  for (final dynamic side in <dynamic>[local, remote]) {
    if (side is! List) continue;
    for (final dynamic row in side) {
      if (row is Map && row['id'] != null) ids.add('${row['id']}');
      if (row is List && row.isNotEmpty) ids.add('${row[0]}');
    }
  }
  return ids;
}

/// Which account a row names, whichever shape it is in.
String _accountOf(dynamic row) {
  if (row is Map) return '${row['ac'] ?? ''}';
  if (row is List && row.length > 5) return '${row[5]}';
  return '';
}

/// Rows from both sides, keyed by `id`, the local copy winning on a clash. A row
/// with no id is kept as it is rather than merged into another.
///
/// One exception, and it cost him a screen of opening balances: when the device's
/// row names an account that no longer exists and the account's row of the same
/// id names one that does, the account's row is the one kept. That is not an
/// unsaved edit, it is a row left over from before the accounts were rebuilt,
/// and letting it win pointed every entry at nothing - so Accounts showed
/// openings and the account detail showed no transactions at all.
List<dynamic> _unionRows(
  List<dynamic> local,
  List<dynamic> remote, {
  Set<String>? accounts,
}) {
  final Map<String, dynamic> byId = <String, dynamic>{};
  final List<dynamic> loose = <dynamic>[];
  for (final dynamic row in remote) {
    final String id = _idAny(row);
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
      continue;
    }
    dynamic theirs = byId[id];
    if (theirs == null) {
      // The account may hold the same row in the other shape, where the id
      // lives in a different place. Only a row that is the same transaction is
      // taken as the same row; an id that merely collides is a different
      // purchase and is kept.
      final String shape = _shape(row);
      for (final MapEntry<String, dynamic> e in byId.entries.toList()) {
        if (_idAny(e.value) != id) continue;
        if (_shape(e.value) == shape) {
          theirs = e.value;
          break;
        }
      }
      if (theirs == null) {
        byId[id] = row; // a row the account does not have: kept as it is
        continue;
      }
      // The same transaction in the other shape: the account's row is the one
      // kept when it is his own web-era row, so a device copy of it cannot
      // replace it or add a second one.
      if (theirs is List) continue;
    }
    if (theirs is List && row is List) {
      continue; // the account already holds this row; nothing to add
    }
    if (theirs is List && row is Map) {
      // The account holds this row in his own web-era shape and the device
      // holds the same transaction in the app's shape. It used to keep the
      // account's row and throw the device's away - which is how a batch of
      // categorising came back as if he had done nothing. The row keeps the
      // account's shape, with the fields he can change here written into it.
      byId[id] = _applyEdit(theirs, Map<String, dynamic>.from(row), accounts);
      continue;
    }
    if (accounts != null) {
      final String mine = _accountOf(row);
      final String kept = _accountOf(theirs);
      if (mine.isNotEmpty &&
          !accounts.contains(mine) &&
          accounts.contains(kept)) {
        continue; // the account's copy is the one that still points at an account
      }
    }
    byId[id] = row; // the device's copy wins
  }
  return <dynamic>[...byId.values, ...loose];
}

String _idOf(dynamic row) {
  if (row is Map) {
    final dynamic id = row['id'];
    if (id != null) return '$id';
  }
  // A row in the web's own shape names itself in its first field. Without this
  // every web-shaped row on the device was treated as a row with no id and
  // appended beside the account's copy of the same row: the same account or
  // the same purchase stored twice, which is what his document showed.
  if (row is List && row.isNotEmpty) return '${row[0]}';
  return '';
}

/// The same transaction, described by the two shapes. Two rows that agree on
/// day, direction and amount are one purchase stored twice; two rows that share
/// an id and nothing else are two different purchases that happen to collide.
String _shape(dynamic row) {
  if (row is Map) return '${row['d']}|${row['t']}|${_numish(row['a'])}';
  if (row is List && row.length > 3) {
    final String compact = '${row[1]}';
    final String day = compact.length == 8
        ? '${compact.substring(0, 4)}-${compact.substring(4, 6)}-${compact.substring(6)}'
        : compact;
    final int t = _numish(row[2]).toInt();
    return '$day|${t == 1 ? 'in' : (t == 2 ? 'xfer' : 'out')}|${_numish(row[3]) / 100}';
  }
  return '';
}

double _numish(dynamic v) =>
    v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

/// A row's id in whichever shape it is written: the first cell of an array row,
/// or the id field of an object row.
String _idAny(dynamic row) {
  if (row is Map && row['id'] != null) return '${row['id']}';
  if (row is List && row.isNotEmpty) return '${row[0]}';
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

/// Every id a list of rows carries, whichever shape the rows are in: the app's
/// own maps and the web app's arrays both name a row by its first field or by
/// `id`.
Set<String> _idsOf(dynamic rows) {
  final Set<String> out = <String>{};
  if (rows is! List) return out;
  for (final dynamic row in rows) {
    if (row is Map && row['id'] != null) {
      out.add('${row['id']}');
    } else if (row is List && row.isNotEmpty) {
      out.add('${row[0]}');
    }
  }
  return out;
}

/// What a save would destroy, said plainly, or null when it is safe.
///
/// This is the guard that 0.1.27 did not have: it took a device copy with one
/// account and ten entries and wrote it over an account holding seven accounts
/// and seventy-one entries. A device copy may add rows the account does not
/// have. It may never remove an account, an entry, a goal or a bill, and it may
/// never change a setting the account already holds unless that setting was
/// changed on this device.
String? shrinkRefusal(
  Map<String, dynamic> merged,
  Map<String, dynamic> remote, {
  Set<String> settingsChanged = const <String>{},
  Map<String, Set<String>> removed = const <String, Set<String>>{},
}) {
  const Map<String, String> rowKeys = <String, String>{
    'accounts': 'account',
    'entries': 'entry',
    'goals': 'goal',
    'bills': 'bill',
  };
  for (final MapEntry<String, String> e in rowKeys.entries) {
    final Set<String> onServer = _idsOf(remote[e.key]);
    if (onServer.isEmpty) continue;
    final Set<String> sending = _idsOf(merged[e.key]);
    // A row he deleted on this device is meant to be gone: it is not a row
    // this save would destroy. Only a row the device never removed counts.
    final Set<String> his = removed[e.key] ?? const <String>{};
    final int missing = onServer
        .where((String id) => !sending.contains(id) && !his.contains(id))
        .length;
    if (missing > 0) {
      final String what = missing == 1
          ? e.value
          : (e.value == 'entry' ? 'entries' : '${e.value}s');
      return 'This save would have removed $missing $what the account holds, so it was not sent.';
    }
  }
  final dynamic rs = remote['settings'];
  final dynamic ms = merged['settings'];
  if (rs is Map && ms is Map) {
    for (final dynamic key in rs.keys) {
      if (settingsChanged.contains(key)) continue;
      if (ms.containsKey(key) && '${ms[key]}' != '${rs[key]}') {
        return 'This save would have changed "$key" on the account, so it was not sent.';
      }
    }
  }
  return null;
}

/// Drops the rows he deleted on this device from a payload, so a save that
/// carries his deletion removes exactly those rows and nothing else.
Map<String, dynamic> applyRemovals(
  Map<String, dynamic> payload,
  Map<String, Set<String>> removed,
) {
  if (removed.isEmpty) return payload;
  final Map<String, dynamic> out = <String, dynamic>{...payload};
  removed.forEach((String key, Set<String> ids) {
    final dynamic rows = out[key];
    if (rows is! List) return;
    out[key] = <dynamic>[
      for (final dynamic row in rows)
        if (!ids.any((String id) => _rowIdOf(row) == id)) row,
    ];
  });
  return out;
}

String _rowIdOf(dynamic row) {
  if (row is Map && row['id'] != null) return '${row['id']}';
  if (row is List && row.isNotEmpty) return '${row[0]}';
  return '';
}

/// One of his rows in the web app's own shape, with the fields he changed in
/// this app written into the slots the web app reads.
///
/// The array is [id, yyyymmdd, direction, piastres, category, account,
/// description, to, merchant, time, tags]. Only the slots the app owns are
/// touched; anything else the account's row carries - tags, a transfer target,
/// a reference - stays exactly as it was.
List<dynamic> _applyEdit(
  List<dynamic> theirs,
  Map<String, dynamic> row,
  Set<String>? accounts,
) {
  final List<dynamic> out = <dynamic>[...theirs];
  while (out.length < 10) {
    out.add('');
  }
  final String date = '${row['d'] ?? ''}'.replaceAll('-', '');
  if (date.length == 8) out[1] = int.tryParse(date) ?? out[1];
  final double amount = _numish(row['a']);
  if (amount != 0) out[3] = (amount * 100).round();
  final String cat = '${row['c'] ?? ''}';
  if (cat.isNotEmpty) out[4] = cat;
  final String acct = '${row['ac'] ?? ''}';
  // An account that no longer exists on either side is not an edit: writing it
  // back would leave the row pointing at nothing, which is the defect that made
  // Accounts show opening balances.
  if (acct.isNotEmpty && (accounts == null || accounts.contains(acct))) {
    out[5] = acct;
  }
  final String note = '${row['note'] ?? ''}';
  if (note.isNotEmpty) out[6] = note;
  final String merchant = '${row['m'] ?? ''}';
  if (merchant.isNotEmpty) out[8] = merchant;
  final String time = '${row['tm'] ?? ''}';
  if (time.isNotEmpty) out[9] = time;
  return out;
}

/// The payload for one save: every key the app did not touch goes back exactly
/// as the account sent it, and only a key whose content actually changed is
/// rebuilt from the merge.
///
/// This is the fix for the save that rewrote his whole document: before it, all
/// seven keys were re-encoded from the app's own partial picture every time, so
/// goals it had never read, bills it did not know about and categories he had
/// edited were replaced or dropped on every keystroke.
Map<String, dynamic> payloadForWrite({
  required Map<String, dynamic> rawRemote,
  required Map<String, dynamic> decodedRemote,
  required Map<String, dynamic> local,
  Map<String, Set<String>> removed = const <String, Set<String>>{},
  Set<String> settingsChanged = const <String>{},
  Map<String, Set<String>> newRows = const <String, Set<String>>{},
  bool categoriesChanged = false,
  Set<String> removedBudgets = const <String>{},
  Set<String> touchedBudgets = const <String>{},
}) {
  final Map<String, dynamic> out = <String, dynamic>{...rawRemote};
  for (final String key in local.keys) {
    // Categories are written only when he changed one here. The app carries a
    // built-in tree of its own, and sending it whenever it differs from the
    // account is what replaced his ids with the app's canonical slugs and left
    // 69 entries pointing at a category that no longer existed.
    if (key == 'categories' && !categoriesChanged) continue;
    dynamic mine = local[key];
    final dynamic theirs = decodedRemote[key];
    Set<String> gone = removed[key] ?? const <String>{};
    // A budget is one key in a map, and only the keys he touched here travel.
    // Sending the whole map would overwrite a budget he changed on the web in
    // the meantime with this device's older copy; sending none of it would let
    // the union put back one he erased. So: his changed keys, and his erased
    // keys as removals.
    if (key == 'budgets') {
      if (touchedBudgets.isEmpty && removedBudgets.isEmpty) continue;
      final Map<String, dynamic> picked = <String, dynamic>{};
      if (mine is Map) {
        for (final String id in touchedBudgets) {
          if (mine.containsKey(id)) picked[id] = mine[id];
        }
      }
      mine = picked;
      gone = <String>{...gone, ...removedBudgets};
    }
    // Only what he changed here travels. The device store is a display cache:
    // a row it holds that the account does not have, and that he did not touch,
    // is not a change and is not sent.
    //
    // Categories go up whole when he changed one, because a category list with
    // rows missing is a list that deletes them on the account.
    final dynamic onlyHisChanges = mine is List && theirs is List
        ? (key == 'categories'
              ? mine
              : (key == 'entries'
                    ? _changedRows(
                        mine,
                        theirs,
                        newRows[key] ?? const <String>{},
                      )
                    : _changedRowsRaw(
                        mine,
                        theirs,
                        newRows[key] ?? const <String>{},
                      )))
        : mine;
    // The key is written only when something in it changed. Comparing the two
    // encodings instead said "changed" for every key the two shapes spell
    // differently, which is how a save that changed nothing rewrote the entries
    // key and dropped twelve rows on his document.
    final bool changed = onlyHisChanges is List
        ? onlyHisChanges.isNotEmpty
        : jsonEncode(onlyHisChanges) != jsonEncode(theirs);
    if (!changed && gone.isEmpty) continue;
    final String serverKey = kServerKeys[key] ?? key;
    if (mine is List && theirs is List) {
      // His changes are written onto the account's own list, in place: same
      // rows, same order, same count. A union was used before, and a union
      // silently collapsed the twelve duplicate-id rows his document carries
      // and shifted every row after them, on a save about one category cell.
      final List<dynamic> rows = _applyChangesOnto(
        theirs,
        onlyHisChanges as List<dynamic>,
      );
      out[serverKey] = jsonEncode(<dynamic>[
        for (final dynamic row in rows)
          if (!gone.contains(_idAny(row))) row,
      ]);
      continue;
    }
    Map<String, dynamic> one = mergePayload(
      <String, dynamic>{key: onlyHisChanges},
      <String, dynamic>{key: theirs},
      settingsChanged: settingsChanged,
      removedBudgets: removedBudgets,
    );
    one = applyRemovals(one, <String, Set<String>>{key: gone});
    out[serverKey] = jsonEncode(
      one[key] ?? (key == 'settings' ? <String, dynamic>{} : <dynamic>[]),
    );
  }
  return out;
}

/// The rows in the device's list that are his changes to the account's copy: a
/// row the account does not have, or a row whose content differs from the
/// account's. A row the account has and the device has not touched is not a
/// change, so it never travels.
List<dynamic> _changedRows(
  List<dynamic> mine,
  List<dynamic> theirs,
  Set<String> madeHere,
) {
  final Map<String, dynamic> byId = <String, dynamic>{};
  for (final dynamic row in theirs) {
    final String id = _idAny(row);
    if (id.isNotEmpty) byId[id] = row;
  }
  final List<dynamic> out = <dynamic>[];
  for (final dynamic row in mine) {
    final String id = _idAny(row);
    if (id.isEmpty) continue;
    final dynamic have = byId[id];
    if (have == null) {
      // A row the account does not have is only his if he made it here. A row
      // that was already in the cache and that he never touched is a leftover
      // of an old copy, and it does not travel: the phone is a screen, not a
      // second ledger.
      if (madeHere.contains(id)) out.add(row);
      continue;
    }
    if (jsonEncode(_normalise(row)) != jsonEncode(_normalise(have))) {
      out.add(row); // a row he changed here
    }
  }
  return out;
}

/// The same for rows that are not entries: compared as they are, so a renamed
/// category counts as a change and an untouched one does not.
List<dynamic> _changedRowsRaw(
  List<dynamic> mine,
  List<dynamic> theirs,
  Set<String> madeHere,
) {
  final Map<String, dynamic> byId = <String, dynamic>{};
  for (final dynamic row in theirs) {
    final String id = _idAny(row);
    if (id.isNotEmpty) byId[id] = row;
  }
  final List<dynamic> out = <dynamic>[];
  for (final dynamic row in mine) {
    final String id = _idAny(row);
    if (id.isEmpty) continue;
    final dynamic have = byId[id];
    if (have == null) {
      if (madeHere.contains(id)) out.add(row);
      continue;
    }
    if (jsonEncode(row) != jsonEncode(have)) out.add(row);
  }
  return out;
}

/// A row reduced to what the two shapes agree on, so a web row and an app row
/// for the same purchase are not counted as a change just because they are
/// stored differently.
Map<String, dynamic> _normalise(dynamic row) {
  if (row is Map) {
    return <String, dynamic>{
      'id': '${row['id']}',
      'd': '${row['d'] ?? ''}',
      'a': _numish(row['a']),
      't': '${row['t'] ?? ''}',
      'c': '${row['c'] ?? ''}',
      'ac': '${row['ac'] ?? ''}',
      'm': '${row['m'] ?? ''}',
    };
  }
  if (row is List) {
    final int t = _numish(row.length > 2 ? row[2] : 0).toInt();
    return <String, dynamic>{
      'id': '${row[0]}',
      'd': '${row.length > 1 ? row[1] : ''}',
      'a': _numish(row.length > 3 ? row[3] : 0) / 100,
      't': t == 1 ? 'in' : (t == 2 ? 'xfer' : 'out'),
      'c': '${row.length > 4 ? row[4] : ''}',
      'ac': '${row.length > 5 ? row[5] : ''}',
      'm': '${row.length > 8 ? row[8] : ''}',
    };
  }
  return <String, dynamic>{};
}

/// The account's own list with his changes written onto it, in place.
///
/// Every row the account holds stays where it is, including rows that share an
/// id - his document has twelve of those, and a union collapses them and shifts
/// everything after them. A change replaces the first row with that id; a row
/// he made is appended.
List<dynamic> _applyChangesOnto(List<dynamic> theirs, List<dynamic> changes) {
  final Map<String, dynamic> byId = <String, dynamic>{};
  for (final dynamic row in changes) {
    final String id = _idAny(row);
    if (id.isNotEmpty) byId.putIfAbsent(id, () => row);
  }
  final Set<String> applied = <String>{};
  final List<dynamic> out = <dynamic>[];
  for (final dynamic row in theirs) {
    final String id = _idAny(row);
    final dynamic change = byId[id];
    if (change == null || applied.contains(id)) {
      out.add(row);
      continue;
    }
    applied.add(id);
    if (row is List && change is Map) {
      out.add(_applyEdit(row, Map<String, dynamic>.from(change), null));
    } else {
      out.add(change);
    }
  }
  for (final dynamic row in changes) {
    final String id = _idAny(row);
    if (id.isEmpty || applied.contains(id)) continue;
    out.add(row); // a row he made here
    applied.add(id);
  }
  return out;
}

/// The shipped taxonomy's ids: the categories the app brings with it.
final Set<String> kDefaultCategoryIds = <String>{
  for (final CatSeed seed in kCategoryTree) seed.id,
};

/// Categories, merged so that the account's set is never eaten by the app's own
/// defaults.
///
/// The rule this replaces was "the device's list wins when it is non-empty",
/// and a fresh install is never empty: it holds the app's default tree before
/// it has ever seen an account. On his phone that replaced 134 real categories
/// with the app's 122 slugs and every entry lost its category.
///
/// Now: the account's list is the base. A category of the shipped tree never
/// replaces or removes one the account holds, and is not added to an account
/// that already has categories. A category he made or edited on this device -
/// any id that is not one of the shipped ones - is added, and wins over the
/// account's copy of the same id.
List<dynamic> _mergeCategories(
  dynamic local,
  dynamic remote, {
  Set<String> removed = const <String>{},
}) {
  final List<dynamic> theirs = remote is List ? remote : const <dynamic>[];
  final List<dynamic> ours = local is List ? local : const <dynamic>[];
  if (theirs.isEmpty) {
    return <dynamic>[
      for (final dynamic c in ours)
        if (!removed.contains(_idOf(c))) c,
    ];
  }
  final Map<String, dynamic> byId = <String, dynamic>{};
  final List<dynamic> loose = <dynamic>[];
  for (final dynamic c in theirs) {
    final String id = _idOf(c);
    if (id.isEmpty) {
      loose.add(c);
    } else {
      byId[id] = c;
    }
  }
  for (final dynamic c in ours) {
    final String id = _idOf(c);
    if (id.isEmpty) continue;
    if (kDefaultCategoryIds.contains(id)) {
      // The app's own tree: never an edit of his, whatever the two texts say.
      continue;
    }
    byId[id] = c; // his category, or his edit of one
  }
  // A category he deleted here is carried as its own list, the way a budget he
  // erased is: without it the account's copy would simply come back on the next
  // read, and the delete would look like it did nothing.
  for (final String id in removed) {
    byId.remove(id);
  }
  return <dynamic>[...byId.values, ...loose];
}
