/// Every main category owns its own colour, on every screen, with or without
/// the account's uuids.
///
/// The defect: a pulled category row carries the uuid its id becomes, and the
/// lookup only knew the seed ids - so every main category fell through to the
/// hash, and two of them landed on the same orange in one bar.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/ids.dart';
import 'package:moneyday/data/taxonomy.dart';
import 'package:moneyday/design/tokens.dart';

void main() {
  final List<CatSeed> mains = kCategoryTree.where((CatSeed c) => c.isMain).toList();

  test('the fifteen main categories hold fifteen different colours', () {
    final List<Color> colors = <Color>[
      for (final CatSeed c in mains) categoryColor(c.id),
    ];
    expect(mains.length, 15);
    expect(colors.toSet().length, colors.length, reason: 'no two share a colour');
  });

  test('a main category is the same colour under its account uuid', () {
    for (final CatSeed c in mains) {
      expect(
        categoryColor(uuidOf(c.id)),
        categoryColor(c.id),
        reason: '${c.id} keeps its colour after a pull',
      );
    }
  });

  test('a bar of three mains never draws the same colour twice', () {
    final Map<String, Color> colors = categoryColors(<String>[
      'food',
      'money',
      'transport',
    ]);
    expect(colors.length, 3);
    expect(colors.values.toSet().length, 3);
  });

  test('the "other" bucket does not borrow a category colour', () {
    final Map<String, Color> colors = categoryColors(<String>['food', '']);
    expect(colors[''] , isNot(colors['food']));
  });

  test('the same set gives the same colours in the same order', () {
    final List<String> ids = <String>['food', 'money', 'transport', 'home'];
    expect(
      categoryColors(ids).toString(),
      categoryColors(ids).toString(),
      reason: 'a repaint must not reshuffle the bar',
    );
  });
}
