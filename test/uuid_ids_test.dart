/// Every id the app sends has to be a uuid the database can take.
///
/// The screenshot that found this: `invalid input syntax for type uuid: "a..."`.
/// The account id was `a1`, the goal id `g1`, the bill id `b1`, and a category
/// that came from the web document was `food`. The `uuid` columns refuse those,
/// and one bad value refuses the whole row - which is how an account was gone
/// at the next launch while the phone still showed it.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/ids.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/row_map.dart';

void main() {
  test('the mapping is fixed: these values may never change', () {
    // uuid v5 over the app's namespace. Pinned here so a later edit cannot move
    // the ids of rows that are already on the account, and so a build on the
    // web gives the same uuids as a build on the phone.
    expect(uuidOf('a1'), '223c2390-8063-5e0d-b04d-65f998353673');
    expect(uuidOf('food'), '02d8f3eb-88bb-5723-a8ea-a09941569d3a');
    expect(uuidOf('g1'), 'f9c64490-3913-547f-a081-b15848cde9c7');
    expect(uuidOf('b1'), 'e3b58590-5e76-5d37-ae6e-b1e427ad753f');
    expect(uuidOf('e1'), '83255f80-6138-56a8-a914-9fc7ecd93452');
  });

  test('a legacy id becomes a uuid, and always the same one', () {
    for (final String legacy in <String>['a1', 'g1', 'b1', 'food', '12']) {
      final String id = uuidOf(legacy);
      expect(isUuid(id), isTrue, reason: '$legacy became $id');
      expect(uuidOf(legacy), id, reason: 'the mapping is stable');
    }
    expect(uuidOf('a1'), isNot(uuidOf('a2')));
  });

  test('a uuid is left exactly as it is', () {
    final String id = newId();
    expect(uuidOf(id), id);
    expect(uuidOf(id.toUpperCase()), id);
  });

  test('an account row carries a uuid, whatever the model calls it', () {
    final Map<String, dynamic> row = accountRow(
      Account(id: 'a1', name: 'Cash', opening: 130),
    );
    expect(isUuid('${row['id']}'), isTrue);
  });

  test('an entry names its account and its category by uuid', () {
    final Map<String, dynamic> row = entryRow(
      Entry(
        id: 'e1',
        date: '2026-12-20',
        amount: 200,
        type: 'out',
        categoryId: 'food',
        accountId: 'egp',
      ),
    );
    expect(isUuid('${row['id']}'), isTrue);
    expect(row['account_id'], uuidOf('egp'));
    expect(row['category_id'], uuidOf('food'));
  });

  test('a goal, a bill and a budget are all named by uuid', () {
    expect(
      isUuid(
        '${goalRow(Goal(id: 'g1', name: 'Trip', saved: 0, target: 100))['id']}',
      ),
      isTrue,
    );
    expect(
      isUuid('${billRow(Bill(id: 'b1', name: 'Rent', amount: 10))['id']}'),
      isTrue,
    );
    expect(budgetRow('food', 100)['category_id'], uuidOf('food'));
  });

  test('a category and its parent are uuids, so the tree survives', () {
    final Map<String, dynamic> row = categoryRow(
      Category(id: 'groceries', en: 'Groceries', ar: 'بقالة', group: 'food'),
    );
    expect(row['id'], uuidOf('groceries'));
    expect(row['parent_id'], uuidOf('food'));
  });
}
