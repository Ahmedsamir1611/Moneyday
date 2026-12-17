/// The two paths where a wrong number could reach him through the account
/// rather than through a tap: a write that loses a race, and a row in another
/// currency counted as if it were pounds.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kSession: 'account',
    MoneyStore.kToken: 'token-for-tests',
  });
  final MoneyStore s = MoneyStore();
  await s.load();
  s.data.accounts.clear();
  s.data.entries.clear();
  s.data.categories.clear();
  s.data.budgets.clear();
  s.data.categories.add(Category(id: 'food', en: 'Food', ar: 'أكل'));
  s.data.accounts.add(Account(id: 'a1', name: 'Cash', kind: 'cash'));
  return s;
}

Entry _e(int id, double amount, {String currency = ''}) => Entry(
  id: id,
  date: '2026-12-10',
  amount: amount,
  type: 'out',
  categoryId: 'food',
  accountId: 'a1',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => MoneyStore.pushOverride = null);

  test('a write that loses the race keeps both sides', () {
    // The account already holds a row this phone has not seen, and a budget the
    // other writer changed. This phone adds one row of its own.
    final Map<String, dynamic> theirs = <String, dynamic>{
      'rev': 9,
      'entries': <dynamic>[
        <dynamic>[
          100,
          '20261210',
          0,
          5000,
          'food',
          'a1',
          'their row',
          0,
          '',
          '10:00',
          '',
        ],
      ],
      'budgets': <String, dynamic>{'food': 3000.0},
      'accounts': <dynamic>[
        <String, dynamic>{'id': 'a1', 'name': 'Cash', 'opening': 0.0},
      ],
    };
    final Map<String, dynamic> local = <String, dynamic>{
      'rev': 8,
      'entries': <dynamic>[
        <dynamic>[
          101,
          '20261210',
          0,
          2000,
          'food',
          'a1',
          'our row',
          0,
          '',
          '11:00',
          '',
        ],
      ],
      'budgets': <String, dynamic>{'food': 1000.0},
      'accounts': <dynamic>[
        <String, dynamic>{'id': 'a1', 'name': 'Cash', 'opening': 0.0},
      ],
    };
    final Map<String, dynamic> merged = payloadForWrite(
      rawRemote: theirs,
      decodedRemote: decodePayload(theirs),
      local: local,
      newRows: <String, Set<String>>{
        'entries': <String>{'101'},
      },
    );
    // The write is shaped the way the account stores it: one JSON string per
    // key under the server's own key names.
    final String entriesJson =
        merged[kServerKeys['entries'] ?? 'entries'] as String;
    final List<dynamic> rows = jsonDecode(entriesJson) as List<dynamic>;
    final Set<dynamic> ids = rows
        .map((dynamic r) => (r as List<dynamic>).first)
        .toSet();
    expect(ids.contains(100), isTrue, reason: 'their row survives');
    expect(ids.contains(101), isTrue, reason: 'our row travels too');
    expect(
      (merged['budgets'] as Map<String, dynamic>)['food'],
      3000.0,
      reason: 'a budget we did not touch keeps the account\'s value',
    );
  });

  test('a row in another currency is not counted as pounds', () async {
    final MoneyStore s = await _store();
    MoneyStore.pushOverride = () async => null;
    s.data.accounts.clear();
    s.data.accounts.add(Account(id: 'a1', name: 'Cash', kind: 'cash'));
    s.data.accounts.add(
      Account(id: 'a2', name: 'Dollar', kind: 'bank', currency: 'USD'),
    );
    s.data.entries.clear();
    s.data.entries.add(_e(1, 100));
    s.data.entries.add(
      Entry(
        id: 2,
        date: '2026-12-10',
        amount: 100,
        type: 'out',
        categoryId: 'food',
        accountId: 'a2',
      ),
    );
    s.data.month = '2026-12';
    s.data.budgets['food'] = 1000;
    expect(
      s.data.budgetSpent,
      100,
      reason: 'a hundred dollars is not a hundred pounds',
    );
    expect(s.data.monthEntries.length, 1);
  });
}
