/// Ids the app makes for itself.
///
/// A row has to exist on the phone before the network does, so the client makes
/// the id. It is a v4 uuid: unique without asking anyone, and the same shape
/// the database's `uuid` columns take, so a row keeps its identity from the
/// first keystroke to the server.
library;

import 'dart:convert';

import 'package:uuid/uuid.dart';

const Uuid _uuid = Uuid();

/// A new id for a row this device is creating.
String newId() => _uuid.v4();

/// Whether [id] is one of ours. A legacy row carries a number as its id (the
/// web app numbered its rows), so anything that is not a uuid belongs to an
/// older document and is read, never reissued.
bool isUuid(String id) => RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-'
  r'[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
).hasMatch(id);

/// The id a row gets on the server, whatever the app calls it locally.
///
/// A row that came from the web document, or from an account added before the
/// ids were uuids, carries `a1`, `food` or a bare number. The `uuid` columns
/// refuse those with `invalid input syntax for type uuid`, and one such value
/// refuses the whole row - which is how an account vanished at the next launch
/// while the phone still showed it.
///
/// The mapping is derived from the old id, so the same old id always becomes the
/// same uuid: an entry that names `a1` and the account saved as `a1` still point
/// at each other after both have been through here. It is a v4-shaped uuid with
/// a stable body, not a random one, for exactly that reason.
String uuidOf(String id) {
  final String clean = id.trim();
  if (clean.isEmpty) return '';
  if (isUuid(clean)) return clean.toLowerCase();
  // FNV-1a over the bytes, twice with different offsets, for 128 bits.
  int h1 = 0x811c9dc5;
  int h2 = 0x01000193;
  for (final int b in utf8.encode(clean)) {
    h1 = ((h1 ^ b) * 0x01000193) & 0xFFFFFFFF;
    h2 = ((h2 ^ b) * 0x85ebca6b) & 0xFFFFFFFF;
    h2 = (h2 ^ (h2 >> 13)) & 0xFFFFFFFF;
  }
  int h3 = 0xc2b2ae35;
  int h4 = 0x27d4eb2f;
  for (final int b in utf8.encode('moneyday:$clean')) {
    h3 = ((h3 ^ b) * 0x27d4eb2f) & 0xFFFFFFFF;
    h4 = ((h4 ^ b) * 0x165667b1) & 0xFFFFFFFF;
  }
  String hex(int v) => v.toRadixString(16).padLeft(8, '0');
  final String raw = '${hex(h1)}${hex(h2)}${hex(h3)}${hex(h4)}';
  // Version 4, variant 8, so it is a well-formed uuid to every reader.
  final String body =
      raw.substring(0, 12) +
      '4' +
      raw.substring(13, 16) +
      '8' +
      raw.substring(17);
  return '${body.substring(0, 8)}-${body.substring(8, 12)}-'
      '${body.substring(12, 16)}-${body.substring(16, 20)}-'
      '${body.substring(20, 32)}';
}
