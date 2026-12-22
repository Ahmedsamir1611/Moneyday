/// Nothing he wrote stays on the phone.
///
/// The account is the store. A save on the account writes no document, no row
/// cache and no profile copy to the device, and a launch on the account reads
/// the account instead of whatever an earlier build left behind. The session is
/// the one thing that stays, because without it every launch would ask for a
/// password again.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/local_cache.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What must not stay on the phone after an account launch. The settings are
/// not here on purpose: a language, a theme and an accent are preferences, not
/// his ledger, and deleting them made every cold start open on the defaults -
/// English and the blue accent - until the account answered. What the blob may
/// hold is asserted separately, so a row cannot ride along inside it.
const List<String> kUserKeys = <String>[
  MoneyStore.kEntries,
  MoneyStore.kAccounts,
  MoneyStore.kCategories,
  MoneyStore.kBudgets,
  MoneyStore.kGoals,
  MoneyStore.kBills,
  MoneyStore.kProfile,
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a save on the account writes no user data to the phone', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      MoneyStore.kSession: 'account',
      MoneyStore.kToken: 'token',
      MoneyStore.kEmail: 'ahmed@example.com',
    });
    final MoneyStore s = MoneyStore();
    await s.load();
    s.databaseMode = true;
    MoneyStore.pushOverride = () async => null;
    MoneyStore.refreshOverride = () async => null;

    await s.saveAccount(Account(id: 'a1', name: 'Cash', opening: 500));
    await s.upsertEntry(
      Entry(
        id: 'e1',
        date: '2026-12-19',
        amount: 100,
        type: 'out',
        accountId: 'a1',
      ),
    );
    await s.setProfile(name: 'Ahmed');

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    for (final String key in kUserKeys) {
      expect(prefs.get(key), isNull, reason: '$key must not be on the phone');
    }
    for (final String key in LocalCache.allKeys) {
      expect(prefs.get(key), isNull, reason: 'no row cache: $key');
    }
    // The session stays: it is a credential, not his data.
    expect(prefs.getString(MoneyStore.kToken), 'token');
    expect(prefs.getString(MoneyStore.kEmail), 'ahmed@example.com');
  });

  test('a launch on the account clears what an earlier build left', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      MoneyStore.kSession: 'account',
      MoneyStore.kToken: 'token',
      MoneyStore.kEmail: 'ahmed@example.com',
      MoneyStore.kEntries: '[{"id":"old","amount":10}]',
      MoneyStore.kSettings: '{"lang":"ar"}',
      MoneyStore.kProfile: '{"name":"Old","avatar":"p1"}',
      LocalCache.keyOf('entries'): '[]',
    });
    final MoneyStore s = MoneyStore();
    await s.load();

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    for (final String key in kUserKeys) {
      expect(prefs.get(key), isNull, reason: '$key is cleared at the launch');
    }
    expect(prefs.get(LocalCache.keyOf('entries')), isNull);
    // The one thing kept: the settings he chose, and only settings.
    final String kept = prefs.getString(MoneyStore.kSettings) ?? '';
    expect(kept, isNot(contains('entries')));
    expect(kept, isNot(contains('amount')));
    expect(
      s.data.settings.lang,
      'ar',
      reason: 'the language he chose is on the first frame',
    );
    expect(s.data.entries, isEmpty, reason: 'the rows come from the account');
    expect(s.loaded, isTrue, reason: 'the app is open, waiting on the account');
    expect(prefs.getString(MoneyStore.kToken), 'token');
  });

  test(
    'the account the phone holds is still known, so no other one opens on it',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        MoneyStore.kSession: 'account',
        MoneyStore.kToken: 'token',
        MoneyStore.kEmail: 'ahmed@example.com',
      });
      final MoneyStore s = MoneyStore();
      await s.load();
      expect(s.accountEmail, 'ahmed@example.com');
      expect(s.addressBeforeSignIn, 'ahmed@example.com');
    },
  );

  test(
    'a switch is refused while a write is still in memory, unsent',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        MoneyStore.kSession: 'account',
        MoneyStore.kToken: 'token',
        MoneyStore.kEmail: 'a@example.com',
      });
      final MoneyStore s = MoneyStore();
      await s.load();
      // The queue lives in memory on the account: this is where a write sits
      // between the save and the account taking it.
      final Ledger queue = Ledger();
      queue.outbox.add(
        SyncOp(
          id: 'op-1',
          table: 'entries',
          kind: TableOp.insert,
          row: <String, dynamic>{'id': 'e1'},
          match: <String, dynamic>{'id': 'e1'},
        ),
      );
      s.ledgerCache = queue;
      expect(s.pendingWrites, 1);

      s.accountEmail = 'b@example.com';
      s.addressBeforeSignIn = 'a@example.com';
      final String? refused = await s.scopeDocumentToAccount();
      expect(
        refused,
        isNotNull,
        reason: 'the switch does not take unsent work',
      );
      expect(refused, contains('1'));
    },
  );
}
