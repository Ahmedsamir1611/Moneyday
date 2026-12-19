/// The account document holds rows in two shapes: the web app's arrays and
/// this app's objects. Both are read now, and a save keeps both.
///
/// The mixed document here mirrors his: four sample accounts and seven of his
/// in the web's shape, 28 sample entries and 71 of his.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync.dart';

List<dynamic> hisAccount(int id, String name, String kind, double opening) =>
    <dynamic>[id, name, kind, opening];

List<dynamic> hisEntry(
  int id,
  String ymd,
  int type,
  double amount,
  int accountId,
  String merchant,
) => <dynamic>[
  id,
  ymd,
  type,
  amount,
  'groceries',
  accountId,
  '',
  0,
  merchant,
  '18:20',
  '',
];

Map<String, dynamic> demoEntry(int id, double amount) => <String, dynamic>{
  'id': id,
  'd': '2026-12-04',
  'a': amount,
  't': 'out',
  'c': 'groceries',
  'ac': 'a1',
  'n': '',
  'm': 'Carrefour',
  'tm': '19:40',
};

Map<String, dynamic> demoAccount(String id, String name, double opening) =>
    <String, dynamic>{
      'id': id,
      'name': name,
      'kind': 'bank',
      'opening': opening,
    };

/// The document as the server holds it: every value a JSON string.
Map<String, dynamic> document() {
  final List<dynamic> accounts = <dynamic>[
    demoAccount('a1', 'CIB', 21400),
    demoAccount('a2', 'Cash', 3200),
    demoAccount('a3', 'Vodafone Cash', 1650),
    demoAccount('a4', 'CIB Credit Card', 0),
    hisAccount(1, 'Cash', 'cash', 5000),
    hisAccount(2, 'HSBC', 'bank', 159126),
    hisAccount(3, 'Telda', 'wallet', 450),
    hisAccount(4, 'Vodafone Cash', 'wallet', 378),
    hisAccount(5, 'QNB Alahli', 'bank', 128207),
    hisAccount(6, 'NBE', 'bank', 0),
    hisAccount(7, 'CIB', 'bank', 0),
  ];
  final List<dynamic> entries = <dynamic>[
    for (int i = 900; i <= 927; i++) demoEntry(i, 100.0 + i),
    for (int i = 1; i <= 71; i++)
      hisEntry(i, '20261129', 0, 31894, 2, 'Talabat'),
  ];
  final Map<String, dynamic> raw = <String, dynamic>{
    'accounts': accounts,
    'entries': entries,
    'bills': <dynamic>[
      <dynamic>[1, 'Internet', 45000, 18, 2, 1, '2026-12', 0, ''],
    ],
    'goals': <dynamic>[
      <dynamic>[1, 'Phone', 900000, 120000],
    ],
    'budgets': <String, dynamic>{'groceries': 3000, 'rent': 9000},
    'categories': <dynamic>[
      <String, dynamic>{
        'id': 'groceries',
        'en': 'Groceries',
        'ar': 'بقالة',
        'ic': 'cart',
      },
    ],
    'settings': <String, dynamic>{'accent': 'indigo'},
  };
  final Map<String, dynamic> out = <String, dynamic>{};
  raw.forEach((String k, dynamic v) => out[k] = jsonEncode(v));
  return out;
}

void main() {
  test('both row shapes are read: 11 accounts and 99 entries', () {
    final MoneyData data = MoneyStore.fromPayload(decodePayload(document()));
    expect(data.accounts.length, 11);
    expect(data.entries.length, 99);
    expect(
      data.accounts.map((Account a) => a.name),
      containsAll(<String>['HSBC', 'Telda', 'QNB Alahli', 'CIB']),
    );
    // The web's rows are in piasters and come back in pounds.
    expect(
      data.accounts.firstWhere((Account a) => a.name == 'HSBC').opening,
      1591.26,
    );
    expect(data.bills.single.name, 'Internet');
    expect(data.bills.single.amount, 450, reason: 'bills are piasters too');
    expect(data.bills.single.paidMonths, <String>['2026-12']);
    expect(data.goals.single.name, 'Phone');
    expect(data.goals.single.saved, 1200);
    expect(data.entries.where((Entry e) => e.merchant == 'Talabat').length, 71);
  });

  test('a web row keeps its date, type, account and amount', () {
    final MoneyData data = MoneyStore.fromPayload(decodePayload(document()));
    final Entry talabat = data.entries.firstWhere(
      (Entry e) => e.merchant == 'Talabat',
    );
    expect(talabat.date, '2026-11-29');
    expect(talabat.month, '2026-11');
    expect(talabat.type, 'out');
    expect(talabat.amount, 318.94);
    expect(talabat.accountId, '2');
    expect(talabat.time, '18:20');
    expect(talabat.categoryId, 'groceries');
    // The type code the web writes: 1 money in, 2 a transfer, 0 money out.
    final List<dynamic> row = <dynamic>[
      9,
      '20261201',
      1,
      50000,
      'salary',
      3,
      '',
      0,
      'Salary',
      '09:00',
      'a|b',
    ];
    final Entry? inRow = Entry.fromRow(row, data.categories);
    expect(inRow!.type, 'in');
    expect(inRow.tags, <String>['a', 'b']);
    expect(
      Entry.fromRow(<dynamic>[
        10,
        '20261201',
        2,
        500,
        'x',
        1,
        '',
        4,
        '',
        '',
        '',
      ], data.categories)!.type,
      'xfer',
    );
    // A row that is not the shape is refused rather than half-read.
    expect(
      Entry.fromRow(<dynamic>[
        11,
        'yesterday',
        0,
        500,
        'x',
        1,
      ], data.categories),
      isNull,
    );
  });

  test('a save keeps his array rows, it does not drop them', () {
    final Map<String, dynamic> remote = decodePayload(document());
    // What the phone holds today: the sample rows it added, in object shape.
    final MoneyData local = MoneyStore.fromPayload(<String, dynamic>{
      'accounts': <dynamic>[demoAccount('a1', 'CIB', 21400)],
      'entries': <dynamic>[demoEntry(60, 160)],
      'budgets': <String, dynamic>{'groceries': 3000},
    });
    final Map<String, dynamic> localPayload = <String, dynamic>{
      'settings': local.settings.toJson(),
      'entries': <Map<String, dynamic>>[
        for (final Entry e in local.entries) e.toJson(),
      ],
      'accounts': <Map<String, dynamic>>[
        for (final Account a in local.accounts) a.toJson(),
      ],
      'categories': <Map<String, dynamic>>[
        for (final Category c in local.categories) c.toJson(),
      ],
      'budgets': local.budgets,
      'goals': <Map<String, dynamic>>[],
      'bills': <Map<String, dynamic>>[],
    };
    final Map<String, dynamic> merged = mergePayload(localPayload, remote);
    // Through the wire and back, exactly as a save would send it.
    final Map<String, dynamic> sent = decodePayload(encodePayload(merged));

    final List<dynamic> accounts = sent['accounts'] as List<dynamic>;
    final List<dynamic> entries = sent['entries'] as List<dynamic>;
    final int arrayAccounts = accounts.where((dynamic r) => r is List).length;
    final int arrayEntries = entries.where((dynamic r) => r is List).length;
    expect(
      arrayAccounts,
      7,
      reason: 'all seven of his accounts are still in the payload',
    );
    expect(
      arrayEntries,
      71,
      reason: 'all 71 of his entries are still in the payload',
    );
    expect(accounts.length, greaterThanOrEqualTo(11));
    expect(entries.length, greaterThanOrEqualTo(99));
    // And nothing of his is renamed or rewritten on the way through.
    final List<dynamic> kept = accounts.whereType<List<dynamic>>().toList();
    expect(
      kept.map((dynamic r) => (r as List<dynamic>)[1]),
      containsAll(<String>['HSBC', 'Telda', 'QNB Alahli', 'NBE']),
    );
  });

  test('after the read fix a save does not write his rows twice', () async {
    // What the phone holds once it can read both shapes: his rows are in
    // memory as objects, and the account still has them as arrays.
    final Map<String, dynamic> decoded = decodePayload(document());
    final MoneyStore store = MoneyStore();
    store.noteAccountCopy(decoded);
    store.data = MoneyStore.fromPayload(decoded);
    expect(store.data.accounts.length, 11);

    final Map<String, dynamic> local = store.localPayloadForAccount();
    final List<dynamic> accountsLocal = local['accounts'] as List<dynamic>;
    final List<dynamic> entriesLocal = local['entries'] as List<dynamic>;
    // None of his rows is in the local payload: they are the web app's, and a
    // save leaves them exactly as they are.
    expect(
      accountsLocal.where(
        (dynamic a) => (a as Map<String, dynamic>)['name'] == 'HSBC',
      ),
      isEmpty,
    );
    expect(
      entriesLocal.where(
        (dynamic e) => (e as Map<String, dynamic>)['m'] == 'Talabat',
      ),
      isEmpty,
    );

    final Map<String, dynamic> merged = decodePayload(
      encodePayload(mergePayload(local, decoded)),
    );
    final List<dynamic> accounts = merged['accounts'] as List<dynamic>;
    final List<dynamic> entries = merged['entries'] as List<dynamic>;
    expect(
      accounts.length,
      11,
      reason: 'one row per account, never a second copy',
    );
    expect(entries.length, 99, reason: 'one row per entry');
    expect(accounts.where((dynamic r) => r is List).length, 7);
    expect(entries.where((dynamic r) => r is List).length, 71);
  });

  test('his rows are never copied as objects, whichever key the copy is under', () {
    // The account's copy as the server hands it: prefixed keys. The guard used
    // to look only for the short key, find nothing, and write an object twin of
    // every one of his rows. That is the duplicate that reached his document.
    final Map<String, dynamic> raw = <String, dynamic>{
      for (final MapEntry<String, dynamic> e in document().entries)
        e.key: jsonDecode(e.value as String),
    };
    final MoneyStore store = MoneyStore();
    store.noteAccountCopy(raw);
    store.data = MoneyStore.fromPayload(decodePayload(raw));
    final Map<String, dynamic> local = store.localPayloadForAccount();
    expect(
      (local['accounts'] as List<dynamic>).length,
      4,
      reason: 'only the four sample accounts are ours to write',
    );
    expect(
      (local['entries'] as List<dynamic>).length,
      28,
      reason: 'only the sample entries are ours to write',
    );
    for (final dynamic a in local['accounts'] as List<dynamic>) {
      expect(
        (a as Map<String, dynamic>)['id'],
        startsWith('a'),
        reason:
            'an id like 2 is one of his array rows, never written as an object',
      );
    }

    // And the same when the copy has already been folded to short keys.
    final MoneyStore folded = MoneyStore();
    folded.noteAccountCopy(decodePayload(raw));
    folded.data = MoneyStore.fromPayload(decodePayload(raw));
    final Map<String, dynamic> local2 = folded.localPayloadForAccount();
    expect((local2['accounts'] as List<dynamic>).length, 4);
    expect((local2['entries'] as List<dynamic>).length, 28);
  });
}
