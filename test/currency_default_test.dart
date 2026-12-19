/// A new device reports in its country's currency, not in the account's own
/// default.
///
/// The fault: skipping onboarding left country EG with currency USD, and the
/// Add account sheet opened with USD already chosen, so an Egyptian user's first
/// account was recorded in dollars. A currency he picks is his and never moves;
/// only the default follows the country.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/format.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _fresh() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  MoneyStore.pushOverride = () async => null;
  MoneyStore.refreshOverride = () async => null;
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a device that skipped onboarding reports in EGP for Egypt', () async {
    final MoneyStore s = await _fresh();
    expect(s.data.settings.country, 'EG');
    expect(s.data.defaultCurrency, 'EGP');
  });

  test(
    'an account payload that says USD does not override the country',
    () async {
      final MoneyStore s = await _fresh();
      // What a merge can bring: the account's own default settings.
      s.data = MoneyStore.fromPayload(<String, dynamic>{
        'settings': <String, dynamic>{'country': 'EG', 'cur': 'USD'},
      });
      await s.applyCurrencyDefault();
      expect(s.data.defaultCurrency, 'EGP');
    },
  );

  test('a currency he chose is never overridden by the country', () async {
    final MoneyStore s = await _fresh();
    await s.setCurrency('USD');
    // The country changes without a currency pick: the default must not pull
    // his dollars back to pounds.
    s.data.settings = s.data.settings.copyWith(country: 'EG', currency: 'USD');
    await s.applyCurrencyDefault();
    expect(s.data.defaultCurrency, 'USD', reason: 'his choice wins');
  });

  test('every country the app maps derives its own currency', () async {
    for (final MapEntry<String, String> e in kCountryCurrency.entries) {
      final MoneyStore s = await _fresh();
      s.data.settings = s.data.settings.copyWith(
        country: e.key,
        currency: 'USD',
      );
      await s.applyCurrencyDefault();
      expect(s.data.defaultCurrency, e.value, reason: 'country ${e.key}');
    }
  });

  test('the account sheet starts in the country currency', () async {
    final MoneyStore s = await _fresh();
    // What the Add account sheet reads for a new account's currency.
    expect(s.data.defaultCurrency, 'EGP');
  });

  test('a stored document saying USD still opens in EGP for Egypt', () async {
    // The real path: the document is already on the device when the app starts,
    // carrying the account's own default of USD. Reading it must not leave an
    // Egyptian device in dollars.
    SharedPreferences.setMockInitialValues(<String, Object>{
      MoneyStore.kSettings:
          '{"country":"EG","cur":"USD","lang":"en","monthStart":25}',
    });
    final MoneyStore s = MoneyStore();
    await s.load();
    MoneyStore.pushOverride = () async => null;
    MoneyStore.refreshOverride = () async => null;
    expect(s.data.settings.country, 'EG');
    expect(s.data.defaultCurrency, 'EGP');
  });
}
