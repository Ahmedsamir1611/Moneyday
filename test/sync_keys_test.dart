/// A save writes only the key whose content changed.
///
/// What this covers: on 0.1.29 the app re-encoded all seven keys from its own
/// partial picture on every save. Between rev 232 and rev 253 that added 22
/// entries, deleted two of his, deleted thirteen categories, deleted four bills,
/// deleted his goal, and lost every category edit he had made. These tests hold
/// the rule that stops it: a key the app did not touch goes back to the account
/// exactly as the account sent it, and a key it did touch only gains rows.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/sync.dart';

Map<String, dynamic> rawAccount() {
  final Map<String, dynamic> decoded = <String, dynamic>{
    'settings': <String, dynamic>{
      'monthStart': 25,
      'theme': 'dark',
      'cur': 'EGP',
    },
    'accounts': <dynamic>[
      <dynamic>[1, 'Cash', 'cash', 13000],
    ],
    'entries': <dynamic>[
      <dynamic>[
        7,
        20261210,
        0,
        4650,
        'other',
        '1',
        '',
        '',
        'Carrefour',
        '12:10',
      ],
    ],
    'categories': <dynamic>[
      <String, dynamic>{'id': 'life', 'en': 'Life', 'ar': 'معيشة'},
      <String, dynamic>{
        'id': 'groceries',
        'en': 'Groceries',
        'ar': 'بقالة',
        'g': 'life',
      },
    ],
    'budgets': <String, dynamic>{'groceries': 500.0},
    'goals': <dynamic>[
      <String, dynamic>{
        'id': 'g1',
        'name': 'New laptop',
        'saved': 12000.0,
        'target': 28000.0,
      },
    ],
    'bills': <dynamic>[
      <String, dynamic>{
        'id': 'b1',
        'name': 'Internet',
        'amount': 350.0,
        'day': 5,
      },
      <String, dynamic>{
        'id': 'b2',
        'name': 'Netflix',
        'amount': 200.0,
        'day': 9,
      },
    ],
  };
  return <String, dynamic>{
    for (final MapEntry<String, String> e in kServerKeys.entries)
      e.value: jsonEncode(decoded[e.key]),
  };
}

Map<String, dynamic> decodedOf(Map<String, dynamic> raw) => decodePayload(raw);

/// The app's own picture: his accounts and entries, the entry now categorised.
/// It knows nothing about his bills or goals.
Map<String, dynamic> appAfterCategorising() => <String, dynamic>{
  'settings': <String, dynamic>{
    'monthStart': 25,
    'theme': 'dark',
    'cur': 'EGP',
  },
  'accounts': <dynamic>[
    <String, dynamic>{
      'id': '1',
      'name': 'Cash',
      'kind': 'cash',
      'opening': 130.0,
    },
  ],
  'entries': <dynamic>[
    <String, dynamic>{
      'id': 7,
      'd': '2026-12-10',
      'a': 46.5,
      't': 'out',
      'c': 'groceries',
      'ac': '1',
      'm': 'Carrefour',
      'tm': '12:10',
    },
  ],
  'categories': <dynamic>[
    <String, dynamic>{'id': 'life', 'en': 'Life', 'ar': 'معيشة'},
    <String, dynamic>{
      'id': 'groceries',
      'en': 'Groceries',
      'ar': 'بقالة',
      'g': 'life',
    },
  ],
  'budgets': <String, dynamic>{'groceries': 500.0},
  'goals': <dynamic>[],
  'bills': <dynamic>[],
};

void main() {
  test(
    'categorising one entry leaves bills, goals and settings byte-identical',
    () {
      final Map<String, dynamic> raw = rawAccount();
      final Map<String, dynamic> sent = payloadForWrite(
        rawRemote: raw,
        decodedRemote: decodedOf(raw),
        local: appAfterCategorising(),
      );
      expect(
        sent['money-tracker.bills.v1'],
        raw['money-tracker.bills.v1'],
        reason: 'a categorising save must not touch his bills',
      );
      expect(
        sent['money-tracker.goals.v1'],
        raw['money-tracker.goals.v1'],
        reason: 'his goal survives a save that never read it',
      );
      expect(
        sent['money-tracker.settings.v1'],
        raw['money-tracker.settings.v1'],
        reason: 'his period is not rewritten by a save about a category',
      );
      expect(
        sent['money-tracker.categories.v1'],
        raw['money-tracker.categories.v1'],
        reason: 'categories did not change either',
      );
    },
  );

  test('the entry he categorised carries the new category in the payload', () {
    final Map<String, dynamic> raw = rawAccount();
    final Map<String, dynamic> sent = payloadForWrite(
      rawRemote: raw,
      decodedRemote: decodedOf(raw),
      local: appAfterCategorising(),
    );
    final List<dynamic> entries =
        jsonDecode(sent['money-tracker.entries.v1'] as String) as List<dynamic>;
    final dynamic row = entries.single;
    expect(
      '${row is List ? row[4] : (row as Map)['c']}',
      'groceries',
      reason: 'his category edit is the reason for the save',
    );
    expect(entries.length, 1, reason: 'one row in, one row out: no duplicate');
  });

  test('a save never reduces a key below what the account held', () {
    final Map<String, dynamic> raw = rawAccount();
    final Map<String, dynamic> sent = payloadForWrite(
      rawRemote: raw,
      decodedRemote: decodedOf(raw),
      local: appAfterCategorising(),
    );
    for (final String key in <String>[
      'bills',
      'goals',
      'accounts',
      'entries',
      'categories',
    ]) {
      final String serverKey = kServerKeys[key]!;
      final dynamic before = jsonDecode(raw[serverKey] as String);
      final dynamic after = jsonDecode(sent[serverKey] as String);
      final int n = before is List ? before.length : (before as Map).length;
      final int m = after is List ? after.length : (after as Map).length;
      expect(
        m,
        greaterThanOrEqualTo(n),
        reason: '$key lost rows on the way out',
      );
    }
  });

  test('an app that knows nothing about goals does not delete the goal', () {
    final Map<String, dynamic> raw = rawAccount();
    final Map<String, dynamic> local = appAfterCategorising()
      ..['goals'] = <dynamic>[];
    final Map<String, dynamic> sent = payloadForWrite(
      rawRemote: raw,
      decodedRemote: decodedOf(raw),
      local: local,
    );
    final List<dynamic> goals =
        jsonDecode(sent['money-tracker.goals.v1'] as String) as List<dynamic>;
    expect(goals.length, 1);
    expect((goals.single as Map<String, dynamic>)['name'], 'New laptop');
  });

  test('a goal he deleted on this device does leave', () {
    final Map<String, dynamic> raw = rawAccount();
    final Map<String, dynamic> sent = payloadForWrite(
      rawRemote: raw,
      decodedRemote: decodedOf(raw),
      local: appAfterCategorising(),
      removed: <String, Set<String>>{
        'goals': <String>{'g1'},
      },
    );
    final List<dynamic> goals =
        jsonDecode(sent['money-tracker.goals.v1'] as String) as List<dynamic>;
    expect(goals, isEmpty);
  });

  test('a stale row the device holds and he never touched never travels', () {
    final Map<String, dynamic> raw = rawAccount();
    final Map<String, dynamic> local = appAfterCategorising();
    // The cache also holds a row from an old copy of the ledger - the shape that
    // used to travel up and add itself back.
    (local['entries'] as List<dynamic>).add(<String, dynamic>{
      'id': 999,
      'd': '2026-11-29',
      'a': 10.0,
      't': 'out',
      'c': 'other',
      'ac': '1',
      'm': 'old copy',
    });
    final Map<String, dynamic> sent = payloadForWrite(
      rawRemote: raw,
      decodedRemote: decodedOf(raw),
      local: local,
      newRows: <String, Set<String>>{
        'entries': <String>{'7'},
      },
    );
    final List<dynamic> entries =
        jsonDecode(sent['money-tracker.entries.v1'] as String) as List<dynamic>;
    final Set<String> ids = <String>{
      for (final dynamic row in entries)
        '${row is List ? row[0] : (row as Map)['id']}',
    };
    expect(
      ids.contains('999'),
      isFalse,
      reason: 'the device copy is a cache; it is not a change',
    );
    expect(ids.contains('7'), isTrue, reason: 'the account row is still there');
  });

  test('a row he made here does travel', () {
    final Map<String, dynamic> raw = rawAccount();
    final Map<String, dynamic> local = appAfterCategorising();
    (local['entries'] as List<dynamic>).add(<String, dynamic>{
      'id': 8,
      'd': '2026-12-17',
      'a': 12.0,
      't': 'out',
      'c': 'groceries',
      'ac': '1',
      'm': 'Seated',
    });
    final Map<String, dynamic> sent = payloadForWrite(
      rawRemote: raw,
      decodedRemote: decodedOf(raw),
      local: local,
      newRows: <String, Set<String>>{
        'entries': <String>{'7', '8'},
      },
    );
    final List<dynamic> entries =
        jsonDecode(sent['money-tracker.entries.v1'] as String) as List<dynamic>;
    final Set<String> ids = <String>{
      for (final dynamic row in entries)
        '${row is List ? row[0] : (row as Map)['id']}',
    };
    expect(
      ids.contains('8'),
      isTrue,
      reason: 'a row he typed here is a change and goes up',
    );
  });

  test('a row he edited here does travel', () {
    final Map<String, dynamic> raw = rawAccount();
    final Map<String, dynamic> sent = payloadForWrite(
      rawRemote: raw,
      decodedRemote: decodedOf(raw),
      local: appAfterCategorising(),
    );
    final List<dynamic> entries =
        jsonDecode(sent['money-tracker.entries.v1'] as String) as List<dynamic>;
    final dynamic row = entries.firstWhere(
      (dynamic r) => '${r is List ? r[0] : (r as Map)['id']}' == '7',
    );
    expect('${row is List ? row[4] : (row as Map)['c']}', 'groceries');
  });

  test('the app never writes its own canonical categories over his', () {
    final Map<String, dynamic> raw = rawAccount();
    // The device carries the app's built-in tree - canonical slugs, not his.
    final Map<String, dynamic> local = appAfterCategorising()
      ..['categories'] = <dynamic>[
        <String, dynamic>{
          'id': 'appliances',
          'en': 'Appliances',
          'ar': 'أجهزة',
        },
        <String, dynamic>{
          'id': 'bakery',
          'en': 'Bakery',
          'ar': 'فرن',
          'g': 'food',
        },
        <String, dynamic>{
          'id': 'uncategorized',
          'en': 'Uncategorized',
          'ar': 'غير مصنف',
        },
      ];
    final Map<String, dynamic> sent = payloadForWrite(
      rawRemote: raw,
      decodedRemote: decodedOf(raw),
      local: local,
    );
    expect(
      sent['money-tracker.categories.v1'],
      raw['money-tracker.categories.v1'],
      reason: 'his category rows are the only ones that may travel; the built-in tree is a starting point, not a write',
    );
  });

  test('a category he changed here does go up', () {
    final Map<String, dynamic> raw = rawAccount();
    final Map<String, dynamic> local = appAfterCategorising()
      ..['categories'] = <dynamic>[
        <String, dynamic>{'id': 'life', 'en': 'Life', 'ar': 'معيشة'},
        <String, dynamic>{
          'id': 'groceries',
          'en': 'Groceries at home',
          'ar': 'بقالة',
          'g': 'life',
        },
      ];
    final Map<String, dynamic> sent = payloadForWrite(
      rawRemote: raw,
      decodedRemote: decodedOf(raw),
      local: local,
      categoriesChanged: true,
    );
    final List<dynamic> cats = jsonDecode(
      sent['money-tracker.categories.v1'] as String,
    ) as List<dynamic>;
    expect(cats.length, 2, reason: 'his two rows, one renamed');
    expect((cats[1] as Map<String, dynamic>)['en'], 'Groceries at home');
  });

  test(
    'a save that changes nothing sends the account its own document back',
    () {
      final Map<String, dynamic> raw = rawAccount();
      final Map<String, dynamic> sent = payloadForWrite(
        rawRemote: raw,
        decodedRemote: decodedOf(raw),
        local: decodedOf(raw),
      );
      expect(sent, raw);
    },
  );
}
