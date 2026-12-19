/// The account's categories are the account's, and the app's shipped tree is
/// not local content.
///
/// What happened on his phone: the account held 134 categories - the web app's
/// numeric ids plus his two own ones - and the device held the app's default
/// taxonomy. The merge rule said "the device's list wins when it is non-empty",
/// so the defaults replaced his 134 with the app's 122 slugs, and every one of
/// his 72 entries lost the category it pointed at.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/sync.dart';

// The account's own set: the web app's numeric ids and the two he made.
List<Map<String, dynamic>> _accountCategories() => <Map<String, dynamic>>[
  <String, dynamic>{'id': '3', 'en': 'Food', 'ar': 'الأكل'},
  <String, dynamic>{'id': '20', 'en': 'Home', 'ar': 'البيت'},
  <String, dynamic>{'id': '44', 'en': 'Transport', 'ar': 'المواصلات'},
  <String, dynamic>{'id': '72', 'en': 'Health', 'ar': 'الصحة'},
  <String, dynamic>{'id': 'cmx40kt83', 'en': 'Coffee', 'ar': 'قهوة'},
  <String, dynamic>{'id': 'cmxkhhbsa', 'en': 'Gifts', 'ar': 'هدايا'},
];

// The app's own shipped tree, as a device holds it before it has ever seen an
// account: slugs, not his ids.
List<Map<String, dynamic>> _defaultTree() => <Map<String, dynamic>>[
  <String, dynamic>{'id': 'food', 'en': 'Food', 'ar': 'الأكل'},
  <String, dynamic>{
    'id': 'groceries',
    'en': 'Groceries',
    'ar': 'بقالة',
    'group': 'food',
  },
  <String, dynamic>{'id': 'home', 'en': 'Home', 'ar': 'البيت'},
  <String, dynamic>{'id': 'transport', 'en': 'Transport', 'ar': 'المواصلات'},
];

List<Map<String, dynamic>> _entries() => <Map<String, dynamic>>[
  <String, dynamic>{
    'id': 1,
    'date': '2026-12-01',
    'type': 'out',
    'amount': 15000,
    'categoryId': '3',
    'accountId': 'cib',
  },
  <String, dynamic>{
    'id': 2,
    'date': '2026-12-02',
    'type': 'out',
    'amount': 5000,
    'categoryId': '20',
    'accountId': 'cib',
  },
  <String, dynamic>{
    'id': 3,
    'date': '2026-12-03',
    'type': 'out',
    'amount': 900,
    'categoryId': 'cmx40kt83',
    'accountId': 'cib',
  },
];

void main() {
  test(
    'the account keeps every category it has when the device holds defaults',
    () {
      final Map<String, dynamic> merged = mergePayload(
        <String, dynamic>{'categories': _defaultTree(), 'entries': <dynamic>[]},
        <String, dynamic>{
          'categories': _accountCategories(),
          'entries': _entries(),
        },
      );
      final List<dynamic> cats = merged['categories'] as List<dynamic>;
      final Set<String> ids = <String>{
        for (final dynamic c in cats) '${(c as Map<String, dynamic>)['id']}',
      };
      for (final String id in <String>[
        '3',
        '20',
        '44',
        '72',
        'cmx40kt83',
        'cmxkhhbsa',
      ]) {
        expect(
          ids,
          contains(id),
          reason: 'the account\'s category $id survived',
        );
      }
      expect(
        ids,
        isNot(contains('groceries')),
        reason: 'the app\'s shipped default is not added to his account',
      );
    },
  );

  test('every entry that resolved before still resolves after the merge', () {
    final Map<String, dynamic> merged = mergePayload(
      <String, dynamic>{'categories': _defaultTree(), 'entries': <dynamic>[]},
      <String, dynamic>{
        'categories': _accountCategories(),
        'entries': _entries(),
      },
    );
    final Set<String> ids = <String>{
      for (final dynamic c in merged['categories'] as List<dynamic>)
        '${(c as Map<String, dynamic>)['id']}',
    };
    for (final dynamic e in merged['entries'] as List<dynamic>) {
      final String cid = '${(e as Map<String, dynamic>)['categoryId']}';
      expect(ids, contains(cid), reason: 'entry $cid still resolves');
    }
  });

  test(
    'a category he made on the device is added, never replacing the set',
    () {
      final Map<String, dynamic> merged = mergePayload(
        <String, dynamic>{
          'categories': <Map<String, dynamic>>[
            ..._defaultTree(),
            <String, dynamic>{'id': 'cmxnew', 'en': 'Books', 'ar': 'كتب'},
          ],
        },
        <String, dynamic>{'categories': _accountCategories()},
      );
      final Set<String> ids = <String>{
        for (final dynamic c in merged['categories'] as List<dynamic>)
          '${(c as Map<String, dynamic>)['id']}',
      };
      expect(ids, contains('cmxnew'), reason: 'his own category goes up');
      expect(
        ids,
        contains('3'),
        reason: 'and the account\'s set is still there',
      );
      expect(ids, isNot(contains('groceries')));
    },
  );

  test('an account with no categories falls back to the device list', () {
    final Map<String, dynamic> merged = mergePayload(
      <String, dynamic>{'categories': _defaultTree()},
      <String, dynamic>{'categories': <dynamic>[]},
    );
    expect(
      (merged['categories'] as List<dynamic>).length,
      _defaultTree().length,
    );
  });

  test('an entry whose category does not exist survives untouched', () {
    // 29 of his rows point at ids that exist nowhere. They are not to be
    // dropped, rewritten, or turned into a different category.
    final Map<String, dynamic> merged = mergePayload(
      <String, dynamic>{'categories': _defaultTree(), 'entries': <dynamic>[]},
      <String, dynamic>{
        'categories': _accountCategories(),
        'entries': <dynamic>[
          <String, dynamic>{
            'id': 9,
            'date': '2026-12-04',
            'type': 'out',
            'amount': 700,
            'categoryId': '94',
            'accountId': 'cib',
          },
          <String, dynamic>{
            'id': 10,
            'date': '2026-12-04',
            'type': 'out',
            'amount': 800,
            'categoryId': 'uncategorized',
            'accountId': 'cib',
          },
        ],
      },
    );
    final List<dynamic> rows = merged['entries'] as List<dynamic>;
    expect(rows.length, 2);
    expect('${(rows[0] as Map<String, dynamic>)['categoryId']}', '94');
    expect(
      '${(rows[1] as Map<String, dynamic>)['categoryId']}',
      'uncategorized',
    );
  });

  test('categories in the web array shape are read, not dropped', () {
    final Category? c = Category.fromRow(<dynamic>[
      '44',
      'Transport',
      'المواصلات',
      'life',
      'car',
    ]);
    expect(c, isNotNull);
    expect(c!.id, '44');
    expect(c.en, 'Transport');
    expect(c.group, 'life');
    expect(Category.fromRow(<dynamic>['44']), isNull, reason: 'not a category');
  });
}
