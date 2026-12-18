/// The month he is looking at belongs to the screen, not to the account.
///
/// The client spec is blunt about it: `month` is computed, never stored. If it
/// travelled in the payload, a sync would carry one device's month to the other
/// and throw him out of the month he was reading; if it travelled as a setting,
/// two devices would fight over it on every save.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/period.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the payload the account receives has no month in it', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    await store.load();
    store.data = MoneyData(
      settings: Settings(currency: 'EGP', monthStart: 1),
      month: '2026-11',
      accounts: <Account>[
        Account(id: 'egp', name: 'CIB', opening: 1000, currency: 'EGP'),
      ],
      categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
      budgets: <String, double>{},
      goals: <Goal>[],
      bills: <Bill>[],
      entries: <Entry>[],
    );

    final Map<String, dynamic> payload = store.localPayloadForAccount();
    expect(payload.containsKey('month'), isFalse);
    // Nor anywhere inside it: the settings are the only place a month-ish key
    // could hide, and what lives there is the DAY the month starts on.
    expect('${payload['settings']}'.contains('"month"'), isFalse);
    expect(payload['settings'], containsPair('monthStart', 1));
  });

  test('a payload cannot set the month', () {
    final MoneyData d = MoneyStore.fromPayload(<String, dynamic>{
      'month': '2026-11',
      'settings': <String, dynamic>{'monthStart': 1, 'cur': 'EGP'},
      'entries': <dynamic>[],
      'accounts': <dynamic>[],
      'categories': <dynamic>[],
      'budgets': <String, dynamic>{},
      'goals': <dynamic>[],
      'bills': <dynamic>[],
    });
    // The payload's month is ignored: what comes back is the period today
    // falls in, and the screen is free to page away from it afterwards.
    expect(d.month, isNot('2026-11'));
    expect(d.month, periodKeyOf(DateTime.now(), 1));
  });
}
