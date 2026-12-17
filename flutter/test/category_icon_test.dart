/// A category he makes takes an icon, and that icon can be changed later
/// without deleting the category.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  s.data.categories = <Category>[
    Category(id: 'food', en: 'Food', ar: 'الأكل'),
    Category(id: 'groceries', en: 'Groceries', ar: 'بقالة', group: 'food'),
  ];
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a new category keeps the icon he picked', () async {
    final MoneyStore s = await _store();
    final Category? made = await s.addCategory(
      'Gym',
      parent: 'food',
      icon: 'gym',
    );
    expect(made, isNotNull);
    expect(made!.icon, 'gym');
    expect(s.data.categoryOf(made.id)?.icon, 'gym');
  });

  test('the icon can be changed afterwards', () async {
    final MoneyStore s = await _store();
    final Category? made = await s.addCategory(
      'Gym',
      parent: 'food',
      icon: 'gym',
    );
    final bool ok = await s.editCategory(
      made!.id,
      name: 'Gym',
      emoji: '',
      icon: 'heartpulse',
    );
    expect(ok, isTrue);
    expect(s.data.categoryOf(made.id)?.icon, 'heartpulse');
  });

  test('leaving the icon out keeps the one it has', () async {
    final MoneyStore s = await _store();
    final Category? made = await s.addCategory(
      'Gym',
      parent: 'food',
      icon: 'gym',
    );
    await s.editCategory(made!.id, name: 'Gym and fitness', emoji: '');
    final Category? after = s.data.categoryOf(made.id);
    expect(after?.en, 'Gym and fitness');
    expect(after?.icon, 'gym', reason: 'a rename does not drop the mark');
  });
}
