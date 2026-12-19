/// A refusal he cannot read is a tap that does nothing.
///
/// He added a movement bigger than the account's balance, the app stopped him,
/// and said nothing at all: the sentence was written to the shell's toast, and
/// the entry page sits over the shell. The reason now lives on the store and
/// the page prints it.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _phone({String lang = 'en'}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kSession: 'account',
    MoneyStore.kToken: 'token',
  });
  final MoneyStore s = MoneyStore();
  await s.load();
  MoneyStore.pushOverride = () async => null;
  MoneyStore.refreshOverride = () async => null;
  if (lang != 'en') await s.setLang(lang);
  await s.saveAccount(Account(id: 'a1', name: 'Cash', opening: 500));
  // No account write is attempted from this test: the point is the refusal.
  s.accountToken = '';
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'a movement bigger than the balance says so, with both numbers',
    () async {
      final MoneyStore s = await _phone();
      final bool written = await s.upsertEntry(
        Entry(
          id: 'e1',
          date: '2026-12-19',
          amount: 900,
          type: 'out',
          accountId: 'a1',
        ),
      );

      expect(written, isFalse, reason: 'nothing is written');
      expect(s.lastRefusal, isNotEmpty, reason: 'and the reason is kept');
      expect(s.lastRefusal, contains('Cash'));
      expect(s.lastRefusal, contains('500'));
      expect(s.data.entries, isEmpty);
    },
  );

  test('a movement that fits clears the last refusal', () async {
    final MoneyStore s = await _phone();
    await s.upsertEntry(
      Entry(
        id: 'e1',
        date: '2026-12-19',
        amount: 900,
        type: 'out',
        accountId: 'a1',
      ),
    );
    expect(s.lastRefusal, isNotEmpty);
    await s.upsertEntry(
      Entry(
        id: 'e2',
        date: '2026-12-19',
        amount: 100,
        type: 'out',
        accountId: 'a1',
      ),
    );
    expect(s.lastRefusal, isEmpty);
    expect(s.data.entries, hasLength(1));
  });
}
