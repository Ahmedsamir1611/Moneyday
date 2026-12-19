/// Managing the categories from the picker: rename, move and delete.
///
/// The rule these lock in: a delete is the only one that touches his entries,
/// and it only happens when every one of them has a named place to go. A
/// rename and a move leave the entries pointing at the same id, so nothing he
/// recorded changes.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> fresh() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  s.data.categories
    ..clear()
    ..addAll(<Category>[
      Category(id: 'life', en: 'Life', ar: 'معيشة', icon: 'home'),
      Category(id: 'food', en: 'Food', ar: 'أكل', group: 'life', icon: 'cart'),
      Category(
        id: 'coffee',
        en: 'Coffee',
        ar: 'قهوة',
        group: 'life',
        icon: 'cup',
      ),
      Category(id: 'bills', en: 'Bills', ar: 'فواتير', icon: 'bolt'),
      Category(
        id: 'net',
        en: 'Internet',
        ar: 'نت',
        group: 'bills',
        icon: 'wifi',
      ),
    ]);
  s.data.entries
    ..clear()
    ..addAll(<Entry>[
      Entry(
        id: '1',
        date: '2026-12-10',
        amount: 20,
        type: 'out',
        categoryId: 'coffee',
      ),
      Entry(
        id: '2',
        date: '2026-12-11',
        amount: 30,
        type: 'out',
        categoryId: 'coffee',
      ),
      Entry(
        id: '3',
        date: '2026-12-12',
        amount: 40,
        type: 'out',
        categoryId: 'food',
      ),
    ]);
  s.data.budgets
    ..clear()
    ..['coffee'] = 100;
  return s;
}

Category byId(MoneyStore s, String id) =>
    s.data.categories.firstWhere((Category c) => c.id == id);

List<String> kids(MoneyStore s, String group) =>
    s.data.childrenOf(group).map((Category c) => c.id).toList();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a rename changes the name he typed in and leaves the entries where they are', () async {
    final MoneyStore s = await fresh();
    expect(await s.renameCategory('coffee', 'كافيه', ar: true), isTrue);
    expect(byId(s, 'coffee').ar, 'كافيه');
    expect(
      byId(s, 'coffee').en,
      'Coffee',
      reason: 'the other language is not overwritten by a guess',
    );
    expect(s.data.entries.map((Entry e) => e.categoryId).toList(), <String>[
      'coffee',
      'coffee',
      'food',
    ]);
  });

  test('a rename to nothing is refused and changes nothing', () async {
    final MoneyStore s = await fresh();
    expect(await s.renameCategory('coffee', '   '), isFalse);
    expect(byId(s, 'coffee').en, 'Coffee');
  });

  test(
    'a delete with a destination moves every entry and reports how many',
    () async {
      final MoneyStore s = await fresh();
      expect(s.entriesUsing('coffee'), 2);
      final int moved = await s.deleteCategory('coffee', into: 'food');
      expect(moved, 2);
      expect(s.data.entries.map((Entry e) => e.categoryId).toList(), <String>[
        'food',
        'food',
        'food',
      ]);
      expect(s.data.categories.any((Category c) => c.id == 'coffee'), isFalse);
      expect(
        s.data.budgets['food'],
        100,
        reason: 'the budget follows the entries instead of dangling',
      );
      expect(s.data.budgets.containsKey('coffee'), isFalse);
    },
  );

  test('a delete with no destination cancels: nothing is removed and no entry moves', () async {
    final MoneyStore s = await fresh();
    expect(await s.deleteCategory('coffee', into: ''), -1);
    expect(byId(s, 'coffee').id, 'coffee');
    expect(s.data.entries.map((Entry e) => e.categoryId).toList(), <String>[
      'coffee',
      'coffee',
      'food',
    ]);
  });

  test('a delete into itself or into a group heading is refused', () async {
    final MoneyStore s = await fresh();
    expect(await s.deleteCategory('coffee', into: 'coffee'), -1);
    expect(
      await s.deleteCategory('coffee', into: 'life'),
      -1,
      reason: 'a heading cannot hold entries',
    );
    expect(byId(s, 'coffee').id, 'coffee');
  });

  test('a delete on an empty category needs no destination', () async {
    final MoneyStore s = await fresh();
    expect(s.entriesUsing('net'), 0);
    expect(await s.deleteCategory('net', into: ''), 0);
    expect(s.data.categories.any((Category c) => c.id == 'net'), isFalse);
  });

  test(
    'editing a category writes the name and the emoji he typed in one go',
    () async {
      final MoneyStore s = await fresh();
      expect(
        await s.editCategory('coffee', name: 'كافيه', emoji: '☕️', ar: true),
        isTrue,
      );
      final Category c = byId(s, 'coffee');
      expect(c.ar, 'كافيه');
      expect(c.en, 'Coffee');
      expect(c.emoji, '☕️');
      expect(
        c.icon,
        'cup',
        reason: 'the icon name stays, so clearing the emoji brings it back',
      );
      expect(
        s.entriesUsing('coffee'),
        2,
        reason: 'the entries still point at the same id',
      );
    },
  );

  test('an empty emoji clears it, and only the first character of a long one is kept', () async {
    final MoneyStore s = await fresh();
    await s.editCategory('coffee', name: 'Coffee', emoji: '☕️☕️');
    expect(byId(s, 'coffee').emoji, '☕️');
    await s.editCategory('coffee', name: 'Coffee', emoji: '');
    expect(byId(s, 'coffee').emoji, '');
    expect(byId(s, 'coffee').icon, 'cup');
  });

  test('the delete walk moves each entry where he said, and only when every one has a place', () async {
    final MoneyStore s = await fresh();
    expect(s.entriesUsing('coffee'), 2);
    // One entry named, the other not: nothing happens at all.
    expect(
      await s.reassignAndDelete('coffee', <String, String>{'1': 'food'}),
      -1,
    );
    expect(s.entriesUsing('coffee'), 2);
    expect(byId(s, 'coffee').id, 'coffee');
    // Both named, each to its own category.
    final int n = await s.reassignAndDelete('coffee', <String, String>{
      '1': 'food',
      '2': 'net',
    });
    expect(n, 2);
    expect(
      s.data.entries.firstWhere((Entry e) => e.id == '1').categoryId,
      'food',
    );
    expect(
      s.data.entries.firstWhere((Entry e) => e.id == '2').categoryId,
      'net',
    );
    expect(s.data.categories.any((Category c) => c.id == 'coffee'), isFalse);
  });

  test(
    'the walk refuses a destination that is the category itself or a heading',
    () async {
      final MoneyStore s = await fresh();
      expect(
        await s.reassignAndDelete('coffee', <String, String>{
          '1': 'coffee',
          '2': 'food',
        }),
        -1,
      );
      expect(
        await s.reassignAndDelete('coffee', <String, String>{
          '1': 'life',
          '2': 'food',
        }),
        -1,
      );
      expect(s.entriesUsing('coffee'), 2, reason: 'nothing moved');
    },
  );

  test(
    'an empty category deletes with one confirmation and no destination',
    () async {
      final MoneyStore s = await fresh();
      expect(await s.reassignAndDelete('net', <String, String>{}), 0);
      expect(s.data.categories.any((Category c) => c.id == 'net'), isFalse);
    },
  );

  test('a picture is a key on the category, never bytes, and it round-trips through the document', () async {
    final MoneyStore s = await fresh();
    expect(await s.setCategoryPicture('coffee', 'pabc123456789'), isTrue);
    final Map<String, dynamic> row = byId(s, 'coffee').toJson();
    expect(row['pic'], 'pabc123456789');
    expect(
      row.length,
      lessThan(8),
      reason: 'the row carries a key, not an image',
    );
    final Category back = Category.fromJson(row);
    expect(back.pic, 'pabc123456789');
    expect(
      back.icon,
      'cup',
      reason: 'the icon name stays, so the web app still draws a mark',
    );
    expect(
      s.entriesUsing('coffee'),
      2,
      reason: 'pointing at a picture changes no entry',
    );
  });

  test('clearing a picture leaves the icon in place', () async {
    final MoneyStore s = await fresh();
    await s.setCategoryPicture('coffee', 'pabc123456789');
    expect(await s.setCategoryPicture('coffee', ''), isTrue);
    expect(byId(s, 'coffee').pic, '');
    expect(byId(s, 'coffee').icon, 'cup');
    expect(byId(s, 'coffee').toJson().containsKey('pic'), isFalse);
  });

  test(
    'a bank he added carries its logo as a key, the same way a category does',
    () async {
      final Account a = Account(
        id: 'a9',
        name: 'Vodafone Wallet',
        kind: 'bank',
        pic: 'pabc123456789',
      );
      final Map<String, dynamic> row = a.toJson();
      expect(row['pic'], 'pabc123456789');
      expect(row.containsKey('icon'), isFalse);
      final Account back = Account.fromJson(row);
      expect(back.pic, 'pabc123456789');
      expect(back.name, 'Vodafone Wallet');
      expect(
        back.withKey('1234').pic,
        'pabc123456789',
        reason: 'adding a way to name it keeps the logo',
      );
      expect(back.withoutKey('1234').pic, 'pabc123456789');
    },
  );

  test('a move reorders inside its group and keeps the entries', () async {
    final MoneyStore s = await fresh();
    expect(kids(s, 'life'), <String>['food', 'coffee']);
    expect(await s.moveCategory('coffee', index: 0), isTrue);
    expect(kids(s, 'life'), <String>['coffee', 'food']);
    expect(s.data.entries.map((Entry e) => e.categoryId).toList(), <String>[
      'coffee',
      'coffee',
      'food',
    ]);
  });

  test(
    'a move into another group carries the category and its entries',
    () async {
      final MoneyStore s = await fresh();
      expect(await s.moveCategory('coffee', group: 'bills'), isTrue);
      expect(byId(s, 'coffee').group, 'bills');
      expect(kids(s, 'life'), <String>['food']);
      expect(kids(s, 'bills'), <String>['net', 'coffee']);
      expect(
        s.entriesUsing('coffee'),
        2,
        reason: 'the entries still point at the same id',
      );
    },
  );

  test(
    'a group heading is not movable and an unknown group is refused',
    () async {
      final MoneyStore s = await fresh();
      expect(await s.moveCategory('life', group: 'bills'), isFalse);
      expect(await s.moveCategory('coffee', group: 'nope'), isFalse);
      expect(byId(s, 'coffee').group, 'life');
    },
  );
}
