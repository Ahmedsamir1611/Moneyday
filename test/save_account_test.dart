import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('an account saved through the sheet path lands and persists', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    await store.load();
    final int before = store.data.accounts.length;
    final String id = store.nextAccountId();
    await store.saveAccount(
      Account(
        id: id,
        name: 'HSBC',
        kind: 'bank',
        opening: 0,
        keys: <String>['5001'],
        currency: 'EGP',
        icon: '',
      ),
    );
    expect(store.data.accounts.length, before + 1);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(MoneyStore.kAccounts);
    expect(raw, isNotNull);
    expect(raw!.contains('HSBC'), isTrue, reason: 'the name reached the store');
    final MoneyStore again = MoneyStore();
    await again.load();
    final Account back = again.data.accounts.firstWhere(
      (Account a) => a.id == id,
    );
    expect(back.name, 'HSBC');
    expect(back.keys, <String>['5001']);
    expect(back.currency, 'EGP', reason: 'currency survives a reload');
  });
}
