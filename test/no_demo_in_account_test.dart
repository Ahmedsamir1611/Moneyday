import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'a signed-in phone with nothing stored opens empty, not on the seed',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        MoneyStore.kSession: 'account',
      });
      final MoneyStore store = MoneyStore();
      await store.load();
      expect(store.data.entries, isEmpty);
      expect(store.data.accounts, isEmpty);
      expect(store.data.bills, isEmpty);
      expect(store.usingDemoData, isFalse);
      expect(
        store.data.categories.length,
        greaterThan(10),
        reason: 'the categories are not demo data',
      );
    },
  );

  test('guest mode is still the trial', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      MoneyStore.kSession: 'guest',
    });
    final MoneyStore store = MoneyStore();
    await store.load();
    expect(store.session, 'guest');
  });
}
