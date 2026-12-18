/// A second account on a phone that already held the first one's ledger saw
/// that ledger, and the sign-in path pushed it up into the new account.
///
/// The device document now names the account it was read from. A different
/// account signing in sets it aside - whole, readable, never deleted - and
/// starts empty; the same account merges as before.
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/account_scope.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _doc() => <String, dynamic>{
  'settings': <String, dynamic>{'lang': 'ar', 'monthStart': 25},
  'accounts': <dynamic>[
    <dynamic>[1, 'CIB', 'bank', 5000],
  ],
  'entries': <dynamic>[
    <dynamic>[1, 20261210, 0, 4650, 'groceries', '1', '', '', 'Carrefour', '12:10'],
    <dynamic>[2, 20261211, 0, 5000, 'coffee', '1', '', '', 'Costa', '09:30'],
  ],
  'categories': <dynamic>[
    <String, dynamic>{'id': 'groceries', 'en': 'Groceries', 'ar': 'بقالة'},
  ],
  'budgets': <String, dynamic>{},
  'goals': <dynamic>[],
  'bills': <dynamic>[],
};

Future<MoneyStore> _deviceWith(Map<String, dynamic> doc, {String? owner, String? lastEmail}) async {
  final Map<String, Object> seed = <String, Object>{
    MoneyStore.kSettings: jsonEncode(doc['settings']),
    MoneyStore.kEntries: jsonEncode(doc['entries']),
    MoneyStore.kAccounts: jsonEncode(doc['accounts']),
    MoneyStore.kCategories: jsonEncode(doc['categories']),
    MoneyStore.kBudgets: jsonEncode(doc['budgets']),
    MoneyStore.kGoals: jsonEncode(doc['goals']),
    MoneyStore.kBills: jsonEncode(doc['bills']),
  };
  if (owner != null) seed[kDocOwner] = owner;
  if (lastEmail != null) seed[MoneyStore.kEmail] = lastEmail;
  SharedPreferences.setMockInitialValues(seed);
  final MoneyStore s = MoneyStore();
  await s.load();
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('which account the document belongs to', () {
    test('a device holding nothing adopts whoever signs in', () {
      expect(
        ownerVerdict(stored: '', lastAddress: '', account: 'a@x.com'),
        OwnerVerdict.adopt,
        reason: 'no document, nothing to protect',
      );
    });

    test('a document with nothing saying whose it is is never adopted', () {
      // The old build signed out by removing the address and leaving the
      // ledger. On this build that device has a document and no owner, and
      // handing it to the next account is the defect itself.
      expect(
        ownerVerdict(
          stored: '',
          lastAddress: '',
          account: 'b@y.com',
          hasDocument: true,
        ),
        OwnerVerdict.other,
      );
    });

    test('the same account, whatever the capitals', () {
      expect(
        ownerVerdict(stored: 'A@X.com', lastAddress: '', account: 'a@x.com'),
        OwnerVerdict.same,
      );
    });

    test('a different account', () {
      expect(
        ownerVerdict(stored: 'a@x.com', lastAddress: '', account: 'b@y.com'),
        OwnerVerdict.other,
      );
    });

    test('a build from before this rule uses the address it last held', () {
      // No owner was ever written, but the device remembers who was signed in.
      expect(
        ownerVerdict(stored: '', lastAddress: 'a@x.com', account: 'b@y.com'),
        OwnerVerdict.other,
      );
      expect(
        ownerVerdict(stored: '', lastAddress: 'a@x.com', account: 'a@x.com'),
        OwnerVerdict.same,
      );
    });
  });

  group('a second account on a phone that already holds a ledger', () {
    test('it sees nothing of the first account', () async {
      final MoneyStore s = await _deviceWith(_doc(), owner: 'a@x.com');
      expect(s.data.entries.length, 2, reason: 'the device starts with the first account');

      s.accountEmail = 'b@y.com';
      final String? err = await s.scopeDocumentToAccount();

      expect(err, isNull);
      expect(s.data.entries, isEmpty, reason: 'a new account starts empty');
      expect(s.data.accounts, isEmpty);
      expect(
        s.localPayloadForAccount()['entries'],
        isEmpty,
        reason: 'and nothing of the first account can be pushed up',
      );
    });

    test('the first account document is kept whole and readable', () async {
      final MoneyStore s = await _deviceWith(_doc(), owner: 'a@x.com');
      s.accountEmail = 'b@y.com';
      await s.scopeDocumentToAccount();

      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String stashKey = prefs
          .getKeys()
          .firstWhere((String k) => k.startsWith(kStashPrefix), orElse: () => '');
      expect(stashKey, isNotEmpty, reason: 'the document was set aside, not deleted');
      expect(stashKey, contains('a@x.com'));
      final String held = prefs.getString(stashKey) ?? '';
      expect(held, contains('Carrefour'), reason: 'his rows are in the copy');
      expect(held, contains('Costa'));
      expect(held, contains(MoneyStore.kEntries));
      expect(
        prefs.getString(MoneyStore.kEntries),
        isNull,
        reason: 'the live keys are clear, the copy is what holds the data',
      );
      expect(prefs.getString(kDocOwner), 'b@y.com');
    });

    test('the upgrade path: no owner written, the last address decides', () async {
      final MoneyStore s = await _deviceWith(_doc(), lastEmail: 'a@x.com');
      s.accountEmail = 'b@y.com';
      await s.scopeDocumentToAccount();
      expect(s.data.entries, isEmpty);
    });

    test('the same account signing back in still merges as before', () async {
      final MoneyStore s = await _deviceWith(_doc(), owner: 'a@x.com');
      s.accountEmail = 'a@x.com';
      final String? err = await s.scopeDocumentToAccount();
      expect(err, isNull);
      expect(s.data.entries.length, 2, reason: 'its own document is untouched');
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getKeys().where((String k) => k.startsWith(kStashPrefix)),
        isEmpty,
        reason: 'nothing is set aside for its own account',
      );
    });

    test('signing out marks the document with the account it came from', () async {
      final MoneyStore s = await _deviceWith(_doc());
      s.accountEmail = 'a@x.com';
      await s.signOut();
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(kDocOwner), 'a@x.com');
      expect(
        prefs.getString(MoneyStore.kEntries),
        isNotNull,
        reason: 'signing out does not throw the ledger away',
      );
    });
  });

  group('the upgrade path that produced the defect on his phone', () {
    test('an ownerless document is set aside, not given to the next account', () async {
      // 1. A used the app and signed out on the OLD build: the email was
      //    removed and the ledger stayed, with no owner recorded.
      final MoneyStore s = await _deviceWith(_doc());
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(MoneyStore.kEmail), isNull);
      expect(prefs.getString(kDocOwner), isNull);
      expect(s.data.entries.length, 2, reason: 'the old build left the rows');

      // 2. The device upgrades; nothing changes on disk.
      // 3. B signs in.
      s.accountEmail = 'b@y.com';
      final String? err = await s.scopeDocumentToAccount();

      expect(err, isNull);
      expect(s.data.entries, isEmpty, reason: "A's rows never render for B");
      expect(
        s.localPayloadForAccount()['entries'],
        isEmpty,
        reason: "and never sync into B",
      );
      final String stashKey = prefs
          .getKeys()
          .firstWhere((String k) => k.startsWith(kStashPrefix), orElse: () => '');
      expect(stashKey, isNotEmpty, reason: 'held, not deleted');
      expect(prefs.getString(stashKey), contains('Carrefour'));
      expect(prefs.getString(kDocOwner), 'b@y.com');
    });

    test('the device name and phone do not cross to the other account', () async {
      final MoneyStore s = await _deviceWith(_doc());
      await s.setProfile(name: 'Ahmed Samir', phone: '01000000000');
      s.accountEmail = 'b@y.com';
      await s.scopeDocumentToAccount();
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(MoneyStore.kProfile), isNull);
      expect(s.data.settings.name, isEmpty);
      expect(s.data.settings.phone, isEmpty);
    });
  });

  test('a signed-in device with no owner keeps its ledger when the same address signs in', () async {
    // His state on 0.1.50: signed in, never signed out, so the device holds the
    // address it last used and the document is ownerless. The address matches,
    // so the document is his and it merges - nothing is set aside.
    final MoneyStore s = await _deviceWith(_doc(), lastEmail: 'a@x.com');
    expect(s.data.entries.length, 2);
    s.accountEmail = 'a@x.com';
    final String? err = await s.scopeDocumentToAccount();
    expect(err, isNull);
    expect(
      s.data.entries.length,
      2,
      reason: 'his ledger renders: the document was not set aside',
    );
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getKeys().where((String k) => k.startsWith(kStashPrefix)),
      isEmpty,
      reason: 'nothing was stashed for his own account',
    );
    expect(prefs.getString(kDocOwner), 'a@x.com', reason: 'and it is owned now');
  });
}
