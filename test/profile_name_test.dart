/// One name, typed once: the other language's name follows it until he writes
/// something of his own there.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the second name fills itself from the first', () async {
    final MoneyStore s = await _store();
    await s.setProfile(name: 'Ahmed Samir');
    expect(s.data.settings.nameEn, 'Ahmed Samir');
  });

  test('it keeps following while he has not written his own', () async {
    final MoneyStore s = await _store();
    await s.setProfile(name: 'Ahmed Samir');
    await s.setProfile(name: 'Ahmed M. Samir');
    expect(s.data.settings.nameEn, 'Ahmed M. Samir');
  });

  test('a second name he wrote stays his', () async {
    final MoneyStore s = await _store();
    await s.setProfile(name: 'أحمد سمير', nameEn: 'Ahmed Samir');
    await s.setProfile(name: 'أحمد محمد سمير');
    expect(s.data.settings.nameEn, 'Ahmed Samir');
    expect(s.data.settings.name, 'أحمد محمد سمير');
  });

  test('clearing it puts it back to following', () async {
    final MoneyStore s = await _store();
    await s.setProfile(name: 'أحمد سمير', nameEn: 'Ahmed Samir');
    await s.setProfile(nameEn: '');
    await s.setProfile(name: 'أحمد');
    expect(s.data.settings.nameEn, 'أحمد');
  });
}
