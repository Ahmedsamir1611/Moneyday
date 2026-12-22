/// When the phone is read, and when it is not.
///
/// There is no background reader: no RECEIVE_SMS in the manifest, no
/// background package in pubspec, and the only reads were the ones two screens
/// start by hand. A bank listed as recording with the switch on implied more
/// than that, so the app now reads the allowed senders when it comes back to
/// the front, and the page says exactly that.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('with no permission nothing is read and nothing is written', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    await store.load();
    store.data = MoneyData(
      settings: Settings(currency: 'EGP', monthStart: 1),
      month: '2026-12',
      accounts: <Account>[
        Account(id: 'egp', name: 'CIB', opening: 1000, currency: 'EGP'),
      ],
      categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
      budgets: <String, double>{},
      goals: <Goal>[],
      bills: <Bill>[],
      entries: <Entry>[],
    );
    // No platform channel in a test, so the permission is not granted.
    final int written = await store.readSmsNow();
    expect(written, 0);
    expect(store.data.entries, isEmpty);
  });
}
