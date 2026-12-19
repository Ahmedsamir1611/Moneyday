/// A new account opens in his own currency, never the display one.
///
/// The tester: Add account opened with CURRENCY set to USD while every account
/// he has is EGP and he is in Egypt. One tap on Save made a dollar account, and
/// the total across accounts stopped meaning anything.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/format.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/screens/accounts_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _store({
  required String display,
  String country = 'EG',
  List<Account> accounts = const <Account>[],
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  MoneyStore.pushOverride = () async => null;
  MoneyStore.refreshOverride = () async => null;
  s.data = MoneyData(
    settings: Settings(
      lang: 'en',
      currency: display,
      country: country,
      monthStart: 25,
    ),
    accounts: accounts,
    categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[],
    entries: <Entry>[],
    month: '2026-12',
  );
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('with EGP accounts and a USD display it opens in EGP', () async {
    final MoneyStore s = await _store(
      display: 'USD',
      accounts: <Account>[
        Account(
          id: 'cib',
          name: 'CIB',
          kind: 'bank',
          currency: 'EGP',
          opening: 100,
        ),
      ],
    );
    expect(newAccountCurrency(s), 'EGP', reason: 'his own money, not the lens');
  });

  test('with no accounts at all it opens in the country currency', () async {
    final MoneyStore s = await _store(display: 'USD');
    expect(newAccountCurrency(s), kCountryCurrency['EG'] ?? 'EGP');
  });

  test('a different country follows its own currency', () async {
    final MoneyStore s = await _store(display: 'EGP', country: 'SA');
    expect(newAccountCurrency(s), 'SAR');
  });

  test('a card account does not set the currency for a new one', () async {
    final MoneyStore s = await _store(
      display: 'USD',
      accounts: <Account>[
        Account(
          id: 'card',
          name: 'Visa',
          kind: 'card',
          currency: 'USD',
          opening: 0,
        ),
        Account(
          id: 'cib',
          name: 'CIB',
          kind: 'bank',
          currency: 'EGP',
          opening: 100,
        ),
      ],
    );
    expect(newAccountCurrency(s), 'EGP');
  });
}
