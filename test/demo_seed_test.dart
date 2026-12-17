/// The seed is review material, not data: it is loaded only when asked for,
/// it says it is a seed, and any real load clears it.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => MoneyStore.pushOverride = null);

  test('a fresh store is not on the seed', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      MoneyStore.kSession: 'account',
      MoneyStore.kToken: 'token-for-tests',
    });
    final MoneyStore s = MoneyStore();
    await s.load();
    expect(s.usingDemoData, isFalse);
    expect(
      s.data.entries,
      isEmpty,
      reason: 'nothing is invented for a new account',
    );
  });

  test('the seed is marked, and a real document clears the mark', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore s = MoneyStore();
    s.loadDemo();
    expect(s.usingDemoData, isTrue, reason: 'the seed says it is the seed');
    // A real account document replaces it and the mark goes with it.
    final String doc = '{"entries":[],"accounts":[],"categories":[]}';
    await s.restoreBackupPayload(doc);
    expect(s.usingDemoData, isFalse);
  });
}
