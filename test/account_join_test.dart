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
        <String, dynamic>{'id': 'a1', 'name': 'Cash', 'opening': 100.0, 'kind': 'cash'},
      ],
      'entries': <dynamic>[
        // The device's cached row: still names the old web account "1".
        <String, dynamic>{'id': 5, 'd': '2026-12-10', 'a': 40.0, 't': 'out', 'ac': '1', 'm': 'Groceries'},
      ],
    };
    final Map<String, dynamic> remote = <String, dynamic>{
      'accounts': <dynamic>[
        <String, dynamic>{'id': 'a1', 'name': 'Cash', 'opening': 100.0, 'kind': 'cash'},
      ],
      'entries': <dynamic>[
        // The account's row of the same entry, re-pointed at a1.
        <dynamic>[5, 20261210, 0, 4000, 'groceries', 'a1', 'Groceries'],
      ],
    };
    final Map<String, dynamic> merged = mergePayload(local, remote);
    final MoneyData d = MoneyStore.fromPayload(merged);
    expect(d.entries.single.accountId, 'a1', reason: 'the row that still names an account is the one kept');
    expect(d.totalBalance, 60.0, reason: 'the entry lands on the account: 100 opening less 40');
  });

  test('the account row wins over a device copy of the same id, in the other shape', () {
    final Map<String, dynamic> local = <String, dynamic>{
      'accounts': <dynamic>[
        <String, dynamic>{'id': 'a1', 'name': 'Cash', 'opening': 100.0, 'kind': 'cash'},
      ],
      'entries': <dynamic>[
        <String, dynamic>{'id': 5, 'd': '2026-12-10', 'a': 25.0, 't': 'out', 'ac': 'a1', 'm': 'Edited here'},
      ],
    };
    final Map<String, dynamic> remote = <String, dynamic>{
      'accounts': <dynamic>[
        <String, dynamic>{'id': 'a1', 'name': 'Cash', 'opening': 100.0, 'kind': 'cash'},
      ],
      'entries': <dynamic>[
        <dynamic>[5, 20261210, 0, 4000, 'groceries', 'a1', 'Groceries'],
      ],
    };
    final MoneyData d = MoneyStore.fromPayload(mergePayload(local, remote));
    expect(d.entries.single.amount, 40.0,
        reason: 'two rows cannot share an id, and the account is the shared truth');
  });

  test('an account with entries never renders its opening sum', () {
    final Map<String, dynamic> data = <String, dynamic>{
      'accounts': <dynamic>[
        <String, dynamic>{'id': 'a1', 'name': 'Cash', 'opening': 100.0, 'kind': 'cash'},
      ],
      'entries': <dynamic>[
        <dynamic>[1, 20261210, 0, 4000, 'groceries', 'a1', 'Groceries'],
        <dynamic>[2, 20261211, 1, 1000, 'salary', 'a1', 'Salary'],
      ],
    };
    final MoneyData d = MoneyStore.fromPayload(data);
    final double openings = d.accounts.fold<double>(0, (double a, Account x) => a + x.opening);
    expect(openings, 100.0);
    expect(d.totalBalance, 70.0, reason: '100 opening, 40 out, 10 in');
    expect(d.totalBalance, isNot(openings), reason: 'a fixture with entries must not equal its opening sum');
  });
}
