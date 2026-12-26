/// Ids the app makes for itself.
///
/// A row has to exist on the phone before the network does, so the client makes
/// the id. It is a v4 uuid: unique without asking anyone, and the same shape
/// the database's `uuid` columns take, so a row keeps its identity from the
/// first keystroke to the server.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:uuid/uuid.dart';

const Uuid _uuid = Uuid();

/// A new id for a row this device is creating.
String newId() => _uuid.v4();

/// The income tree's own name, on the web document and on the account.
///
/// The document names the main income category `income`. A row's id column is a
/// uuid, so the same category carries [uuidOf]('income') there - and comparing
/// against the name alone found nothing on the account at all, which is how the
/// income side of the entry form came up with no categories under it.
/// The id the income root carries on the account open right now.
///
/// It used to be one constant for every account, because the shipped tree was
/// seeded with the same ids everywhere. `categories.id` is unique across the
/// whole table, not per account, so those shared ids can only ever belong to
/// the first account that seeded them: every account after it is refused with a
/// duplicate key on a row it cannot even see, and its first sync never finishes.
/// The tree is now seeded under the account's own id, so the income root's id is
/// read from that account's tree and this is what the rest of the app asks.
String incomeCategoryId = uuidOf('income');

bool isIncomeId(String id) =>
    id.isNotEmpty && (id == 'income' || id == incomeCategoryId);

/// Whether [id] is one of ours. A legacy row carries a number as its id (the
/// web app numbered its rows), so anything that is not a uuid belongs to an
/// older document and is read, never reissued.
bool isUuid(String id) => RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-'
  r'[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
).hasMatch(id);

/// The namespace the mapped ids live under. A uuid v5 is a hash of a namespace
/// and a name, so this constant is what makes the mapping the same everywhere:
/// the same old id gives the same uuid on the phone, on the web build and on
/// any other client that reads the same tables.
const String kIdNamespace = '3f4a1b2c-5d6e-5f70-8a9b-0c1d2e3f4a5b';

/// The id a row gets on the server, whatever the app calls it locally.
///
/// A row that came from the web document, or from an account added before the
/// ids were uuids, carries `a1`, `food` or a bare number. The `uuid` columns
/// refuse those with `invalid input syntax for type uuid`, and one such value
/// refuses the whole row - which is how an account vanished at the next launch
/// while the phone still showed it.
///
/// This is a uuid v5: SHA-1 over the namespace and the old id. It is a hash and
/// not an arithmetic mix on purpose. The first version of this used FNV, which
/// multiplies past 2^53 and therefore gives one answer on the phone and another
/// in a browser - two clients, two uuids for the same row, and every relation
/// between them broken. SHA-1 is the same numbers everywhere.
String uuidOf(String id) {
  final String clean = id.trim();
  if (clean.isEmpty) return '';
  if (isUuid(clean)) return clean.toLowerCase();
  final List<int> name = <int>[
    ..._hexBytes(kIdNamespace.replaceAll('-', '')),
    ...utf8.encode('moneyday:$clean'),
  ];
  final List<int> h = List<int>.of(sha1.convert(name).bytes.sublist(0, 16));
  h[6] = (h[6] & 0x0f) | 0x50; // version 5
  h[8] = (h[8] & 0x3f) | 0x80; // the RFC 4122 variant
  final String hex = h
      .map((int b) => b.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
      '${hex.substring(20, 32)}';
}

List<int> _hexBytes(String hex) => <int>[
  for (int i = 0; i + 1 < hex.length; i += 2)
    int.parse(hex.substring(i, i + 2), radix: 16),
];
