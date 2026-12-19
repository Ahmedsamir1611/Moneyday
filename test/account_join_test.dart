/// The join between an entry and its account, at the moment the two copies meet.
///
/// What this covers: 0.1.19 shipped and his Accounts screen showed opening
/// balances only. The account's rows had been re-pointed at a1 to a7, but the
/// phone's cached copy still carried the web-era account numbers 1 to 8, and
/// the merge let the device's row win on every id. Every entry then named an
/// account that did not exist, so Accounts fell back to openings and the
/// account detail listed nothing, while Home (which adds every entry without
/// joining) still looked right.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a device row that points at a dead account loses to the account copy that does not', () {
    final Map<String, dynamic> local = <String, dynamic>{
      'accounts': <dynamic>[
        <String, dynamic>{
          'id': 'a1',
          'name': 'Cash',
          'opening': 100.0,
          'kind': 'cash',
        },
      ],
      'entries': <dynamic>[
        // The device's cached row: still names the old web account "1".
        <String, dynamic>{
          'id': 5,
          'd': '2026-12-10',
          'a': 40.0,
          't': 'out',
          'ac': '1',
          'm': 'Groceries',
        },
      ],
    };
    final Map<String, dynamic> remote = <String, dynamic>{
      'accounts': <dynamic>[
        <String, dynamic>{
          'id': 'a1',
          'name': 'Cash',
          'opening': 100.0,
          'kind': 'cash',
        },
      ],
      'entries': <dynamic>[
        // The account's row of the same entry, re-pointed at a1.
        <dynamic>[5, 20261210, 0, 4000, 'groceries', 'a1', 'Groceries'],
      ],
    };
    final Map<String, dynamic> merged = mergePayload(local, remote);
    final MoneyData d = MoneyStore.fromPayload(merged);
    expect(
      d.entries.single.accountId,
      'a1',
      reason: 'the row that still names an account is the one kept',
    );
    expect(
      d.totalBalance,
      60.0,
      reason: 'the entry lands on the account: 100 opening less 40',
    );
  });

  test('the account row wins over a device copy of the same id, in the other shape', () {
    final Map<String, dynamic> local = <String, dynamic>{
      'accounts': <dynamic>[
        <String, dynamic>{
          'id': 'a1',
          'name': 'Cash',
          'opening': 100.0,
          'kind': 'cash',
        },
      ],
      'entries': <dynamic>[
        <String, dynamic>{
          'id': 5,
          'd': '2026-12-10',
          'a': 25.0,
          't': 'out',
          'ac': 'a1',
          'm': 'Edited here',
        },
      ],
    };
    final Map<String, dynamic> remote = <String, dynamic>{
      'accounts': <dynamic>[
        <String, dynamic>{
          'id': 'a1',
          'name': 'Cash',
          'opening': 100.0,
          'kind': 'cash',
        },
      ],
      'entries': <dynamic>[
        <dynamic>[5, 20261210, 0, 4000, 'groceries', 'a1', 'Groceries'],
      ],
    };
    final MoneyData d = MoneyStore.fromPayload(mergePayload(local, remote));
    // One row per id, in the account's own shape, carrying what he changed here.
    // It used to keep the account's amount and drop his edit, which is how a
    // batch of categorising came back as if he had done nothing.
    expect(
      d.entries.single.amount,
      25.0,
      reason: 'his edit is the change; the row is the same row',
    );
    expect(d.entries.single.merchant, 'Edited here');
    expect(
      d.entries.single.categoryId,
      'groceries',
      reason: 'the account slot it did not touch is kept',
    );
  });

  test('an account with entries never renders its opening sum', () {
    final Map<String, dynamic> data = <String, dynamic>{
      'accounts': <dynamic>[
        <String, dynamic>{
          'id': 'a1',
          'name': 'Cash',
          'opening': 100.0,
          'kind': 'cash',
        },
      ],
      'entries': <dynamic>[
        <dynamic>[1, 20261210, 0, 4000, 'groceries', 'a1', 'Groceries'],
        <dynamic>[2, 20261211, 1, 1000, 'salary', 'a1', 'Salary'],
      ],
    };
    final MoneyData d = MoneyStore.fromPayload(data);
    final double openings = d.accounts.fold<double>(
      0,
      (double a, Account x) => a + x.opening,
    );
    expect(openings, 100.0);
    expect(d.totalBalance, 70.0, reason: '100 opening, 40 out, 10 in');
    expect(
      d.totalBalance,
      isNot(openings),
      reason: 'a fixture with entries must not equal its opening sum',
    );
  });

  test('categories fold to one row per name, and the entries follow', () {
    final Map<String, dynamic> data = <String, dynamic>{
      'accounts': <dynamic>[
        <String, dynamic>{
          'id': 'a1',
          'name': 'Cash',
          'opening': 0.0,
          'kind': 'cash',
        },
      ],
      'categories': <dynamic>[
        <String, dynamic>{
          'id': 'u1',
          'en': 'Uncategorized',
          'ar': 'غير مصنف',
          'g': 'life',
        },
        <String, dynamic>{
          'id': 'u2',
          'en': 'Uncategorized',
          'ar': 'غير مصنف',
          'g': 'life',
        },
        <String, dynamic>{
          'id': 'u3',
          'en': 'Uncategorized',
          'ar': 'غير مصنف',
          'g': 'life',
        },
        <String, dynamic>{'id': 't1', 'en': 'Transfer', 'ar': 'تحويل'},
        <String, dynamic>{'id': 't2', 'en': 'Transfer', 'ar': 'تحويل'},
      ],
      'entries': <dynamic>[
        <dynamic>[1, 20261210, 0, 1000, 'u2', 'a1', 'one'],
        <dynamic>[2, 20261211, 0, 2000, 'u3', 'a1', 'two'],
        <dynamic>[3, 20261212, 0, 3000, 't2', 'a1', 'three'],
      ],
    };
    final MoneyData s = MoneyStore.fromPayload(data);
    final List<String> names = <String>[
      for (final Category c in s.categories) c.en,
    ];
    expect(
      names.where((String n) => n == 'Uncategorized').length,
      1,
      reason: 'three rows folded to one',
    );
    expect(
      names.where((String n) => n == 'Transfer').length,
      1,
      reason: 'two rows folded to one',
    );
    expect(s.entries.map((Entry e) => e.categoryId).toSet(), <String>{
      'u1',
      't1',
    }, reason: 'every entry points at the row that survived');
  });
}
