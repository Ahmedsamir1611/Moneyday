/// One answer to "is he signed in".
///
/// He hit the two-answer version on his phone: Home said "Not signed in." on a
/// tap while Settings showed his name, his address and the verified tick. On a
/// Supabase device the old server's token is deliberately empty, so anything
/// that asked for a token said no while the profile said yes.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a database session is signed in, even with no token', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    await store.load();
    await store.enterDatabaseMode();
    expect(
      store.accountToken,
      isEmpty,
      reason: 'nothing is invented for the old server',
    );
    expect(store.signedIn, isTrue, reason: 'the session is the account');
  });

  test('a guest is not signed in', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    await store.load();
    await store.enterGuest();
    expect(store.signedIn, isFalse);
  });

  test(
    'a balance is what the account holds plus what went through it',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final MoneyStore store = MoneyStore();
      await store.load();
      store.data = MoneyData(
        settings: Settings(lang: 'en'),
        month: '2026-12',
        accounts: <Account>[Account(id: 'a1', name: 'Cash')],
        categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
        budgets: <String, double>{},
        goals: <Goal>[],
        bills: <Bill>[],
        entries: <Entry>[
          Entry(
            id: 'e1',
            date: '2026-12-19',
            amount: 5,
            type: 'out',
            accountId: 'a1',
            categoryId: 'food',
          ),
        ],
      );
      // Opening 0, five out: the balance is five down, not zero. A screen that
      // reads 0 here would be counting the opening and ignoring the entry.
      expect(store.data.totalBalance, -5);
      expect(store.data.spent, 5);
    },
  );
}
