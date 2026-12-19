import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('his five accounts make their banks by themselves', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore s = MoneyStore();
    await s.load();
    s.data.accounts.clear();
    s.auto.banks.clear();
    s.data.accounts.addAll(<Account>[
      Account(
        id: 'a1',
        name: 'HSBC',
        kind: 'bank',
        currency: 'EGP',
        icon: 'assets/banks/hsbc.png',
      ),
      Account(
        id: 'a2',
        name: 'QNB Alahli',
        kind: 'bank',
        currency: 'EGP',
        icon: 'assets/banks/qnb.png',
      ),
      Account(id: 'a3', name: 'Telda', kind: 'wallet', currency: 'EGP'),
      Account(id: 'a4', name: 'Vodafone Cash', kind: 'wallet', currency: 'EGP'),
      Account(id: 'a5', name: 'Cash', kind: 'cash', currency: 'EGP'),
    ]);
    s.seedAutoBanks();
    print('banks: ${s.auto.banks.map((b) => b.id).toList()}');
    expect(
      s.auto.banks.map((b) => b.id).toList(),
      containsAll(<String>['hsbc', 'qnb', 'telda', 'vodafonecash']),
    );
  });
}
