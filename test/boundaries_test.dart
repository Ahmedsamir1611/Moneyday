/// Two things the inventory left open, answered by tests rather than reasoning.
///
/// 14: a bill due on day 1 in a cycle that starts on the 25th - which period
///     does the due date fall in, and which one does the page open on.
/// 15: the keyset cursor needs a column that exists. Only the tables that have
///     an `id` can be paged by it; the other two must not be ordered by one.

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/period.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a bill due on day 1 belongs to the cycle that holds that day', () {
    // The cycle starts on the 25th. The 1st of January is in the cycle that
    // began on 25 December; the 1st of December is in the one that began on
    // 25 November. Paying from either page settles that page's cycle.
    expect(periodKeyOfDate('2027-01-01', 25), '2026-12');
    expect(periodKeyOfDate('2026-12-01', 25), '2026-11');
    // The day before the boundary and the day of it, both sides.
    expect(periodKeyOfDate('2026-12-24', 25), '2026-11');
    expect(periodKeyOfDate('2026-12-25', 25), '2026-12');
  });

  test('a launch opens on the period that holds today', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore s = MoneyStore();
    await s.load();
    final DateTime now = DateTime.now();
    expect(
      s.data.month,
      periodKeyOfDate(
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}',
        s.data.settings.monthStart,
      ),
      reason: 'the period on screen is the one today falls in',
    );
  });

  test('only the tables with an id can be paged by one', () {
    // The keyset cursor resumes at (updated_at, id). A table whose identity is
    // something else must never be ordered by an id it does not have - that is
    // an error from the server, not a tie-break.
    const Map<String, String> identityOf = <String, String>{
      'profiles': 'id',
      'accounts': 'id',
      'categories': 'id',
      'bills': 'id',
      'entries': 'id',
      'goals': 'id',
      'budgets': 'category_id',
      'bill_periods': 'bill_id',
    };
    for (final MapEntry<String, String> e in identityOf.entries) {
      final Row row = rowMatch(e.key, <String, dynamic>{
        'id': 'x',
        'category_id': 'c1',
        'bill_id': 'b1',
        'period': '2026-12',
      });
      expect(
        row.keys.first,
        e.value,
        reason: '${e.key} is identified by ${e.value}',
      );
    }
    // The two without an id are the two the cursor cannot page by it.
    for (final String table in <String>['budgets', 'bill_periods']) {
      expect(
        rowMatch(table, <String, dynamic>{'id': 'x'}).keys,
        isNot(contains('id')),
      );
    }
  });
}
