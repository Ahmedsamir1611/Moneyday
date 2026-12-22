/// The Automation screen must never say two things at once about permission.
///
/// The tester's walk: adding an account named CIB turned the "reads bank
/// messages" switch on by itself, while the banner directly above still read
/// "needs permission - does not read your bank messages without your
/// permission". On a phone with no SMS permission the switch starts off and
/// stays off until the permission is held.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/automation.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/sms_inbox.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  MoneyStore.pushOverride = () async => null;
  MoneyStore.refreshOverride = () async => null;
  s.data = MoneyData(
    settings: Settings(lang: 'en', currency: 'EGP', monthStart: 25),
    accounts: <Account>[
      Account(
        id: 'cib',
        name: 'CIB',
        kind: 'bank',
        currency: 'EGP',
        opening: 0,
      ),
    ],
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

  tearDown(() => SmsInbox.granted = false);

  test('a bank added without the permission starts switched off', () async {
    SmsInbox.granted = false;
    final MoneyStore s = await _store();
    final AutoBank b = await s.addAutoBank(en: 'CIB');
    expect(
      b.sms,
      isFalse,
      reason: 'nothing may claim to read without permission',
    );
  });

  test('a bank added with the permission keeps its switch on', () async {
    SmsInbox.granted = true;
    final MoneyStore s = await _store();
    final AutoBank b = await s.addAutoBank(en: 'CIB');
    expect(b.sms, isTrue);
  });
}
