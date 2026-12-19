import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the session, the address and the badge survive a restart', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      MoneyStore.kSession: 'account',
      MoneyStore.kToken: 'a-token',
      MoneyStore.kEmail: 'user@example.com',
      MoneyStore.kVerified: true,
    });
    final MoneyStore store = MoneyStore();
    await store.load();
    expect(store.session, 'account');
    expect(
      store.atGate,
      isFalse,
      reason: 'a signed-in phone does not land on the gate',
    );
    expect(store.signedIn, isTrue);
    expect(store.accountEmail, 'user@example.com');
    expect(store.accountVerified, isTrue);
    expect(store.accountNeedsReauth, isFalse);
  });

  test('a token that did not survive is not a sign-out', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      MoneyStore.kSession: 'account',
      MoneyStore.kEmail: 'user@example.com',
      MoneyStore.kVerified: true,
    });
    final MoneyStore store = MoneyStore();
    await store.load();
    expect(store.atGate, isFalse);
    // A session is the account: there is no token to lose any more, so a
    // device with a stored session is signed in and never asked to sign in
    // again. This test used to assert the opposite, from when a token was the
    // only proof.
    expect(store.signedIn, isTrue);
    expect(store.accountNeedsReauth, isFalse);
    expect(
      store.accountEmail,
      'user@example.com',
      reason: 'the person is still known',
    );
    expect(store.accountVerified, isTrue);
  });

  test('a payload with no verification field cannot clear a proven badge', () {
    final Settings incoming = Settings.fromJson(<String, dynamic>{
      'lang': 'en',
      'email': 'user@example.com',
    });
    expect(
      incoming.emailVerified,
      isFalse,
      reason: 'the payload carried nothing to prove it',
    );
    final Settings kept = incoming.copyWith(emailVerified: true);
    expect(kept.emailVerified, isTrue);
  });

  test('an account payload with no categories still has the standard set', () {
    final MoneyData d = MoneyStore.fromPayload(<String, dynamic>{});
    expect(d.categories.length, greaterThan(10));
  });
}
