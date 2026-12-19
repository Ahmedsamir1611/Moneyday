import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';

void main() {
  test('an account payload with no categories still gets the standard set', () {
    final MoneyData d = MoneyStore.fromPayload(<String, dynamic>{
      'settings': <String, dynamic>{'lang': 'en'},
      'entries': <dynamic>[],
      'accounts': <dynamic>[],
    });
    expect(
      d.categories,
      isNotEmpty,
      reason: 'signing in must not empty the category sheet',
    );
    expect(d.categories.any((Category c) => c.id == 'food'), isTrue);
    expect(d.categories.any((Category c) => c.id == 'rent'), isTrue);
  });

  test('categories the account does carry are kept as they are', () {
    final MoneyData d = MoneyStore.fromPayload(<String, dynamic>{
      'categories': <dynamic>[
        <String, dynamic>{'id': 'mine', 'en': 'Mine'},
      ],
    });
    expect(d.categories.length, 1);
    expect(d.categories.first.id, 'mine');
  });
}
