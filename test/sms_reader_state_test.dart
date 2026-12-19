/// The reader's state, as the app knows it.
///
/// The phone is the only thing that can say whether it will leave the reader
/// alone, so the app asks instead of guessing from the manufacturer: the
/// exemption is requested on every device, and the page shows which of the
/// three states is true - not wanted, wanted but killable, wanted and left
/// alone. A silent stop has to look different from work.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/automation.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'with no banks linked the reader is not wanted and nothing is read',
    () async {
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
      expect(store.readerWanted, isFalse);
      expect(await store.resumeReader(), 0);
      expect(store.readerArmed, isFalse);
      expect(store.data.entries, isEmpty);
    },
  );

  test('the two paths are counted apart', () async {
    // A message written while the app was closed and a message written when he
    // opened it must never read the same, or the device test proves nothing.
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    await store.load();
    expect(store.lastBackgroundAt, isNull);
    expect(store.backgroundReadCount, 0);
    expect(store.lastCatchUpAt, isNull);
    expect(store.catchUpCount, 0);
    // The counters survive a restart, because the background engine and the
    // screen are different processes over the same preferences.
    await store.drainSmsQueue(background: true);
    final MoneyStore again = MoneyStore();
    await again.load();
    expect(again.backgroundReadCount, store.backgroundReadCount);
    expect(again.catchUpCount, store.catchUpCount);
  });

  test('a sender no bank claims becomes a bank he can point at an account', () async {
    // The phone held messages from a sender the catalog does not know, so they
    // were read and dropped: no bank, nowhere to file them.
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
    final AutoBank bank = await store.addBankForSender('+201234567890');
    expect(bank.senders, contains('+201234567890'));
    expect(store.auto.banks.any((AutoBank b) => b.id == bank.id), isTrue);
    // The picker's copy says the sender becomes an account, so it must be one:
    // a rule pointed at nothing catches money and files it nowhere.
    expect(bank.accountId, isNotEmpty);
    expect(
      store.data.accounts.any((Account a) => a.id == bank.accountId),
      isTrue,
    );
  });

  test('draining an empty queue writes nothing and does not throw', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    await store.load();
    expect(await store.drainSmsQueue(), 0);
  });
}
