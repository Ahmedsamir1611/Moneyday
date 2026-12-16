import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/automation.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a bank accepts the senders it was given, normalised', () {
    final AutoBook book = AutoBook();
    final AutoBank b = book.ensure('hsbc', en: 'HSBC');
    b.senders.add('+20 100 123 4567');
    expect(book.forSender('201001234567'), isNotNull);
    expect(book.forSender('+20 100 123 4567'), isNotNull);
    expect(book.forSender('19666'), isNull);
  });

  test('a message with no known sender can still name its bank', () {
    final AutoBook book = AutoBook();
    book.ensure('qnb', en: 'QNB Alahli', ar: 'QNB الأهلي');
    expect(book.forMessage('19666', 'QNB Alahli: purchase of EGP 250.00'), isNotNull);
    expect(book.forMessage('19666', 'something else entirely'), isNull);
  });

  test('the bank list survives a restart and keeps its switches', () {
    final AutoBook book = AutoBook();
    final AutoBank b = book.ensure('cib', en: 'CIB');
    b.sms = false;
    b.notif = true;
    b.accountId = 'a1';
    book.learn('cib', const AutoRule(text: 'purchase at', dir: -1));
    final AutoBook back = AutoBook.fromJson(jsonDecode(jsonEncode(book.toJson())));
    final AutoBank c = back.byId('cib')!;
    expect(c.sms, isFalse);
    expect(c.notif, isTrue);
    expect(c.accountId, 'a1');
    expect(c.rules.single.dir, -1);
  });

  test('a bank is made for each account, with the account it writes into', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      MoneyStore.kSession: 'account',
      MoneyStore.kAccounts: jsonEncode(<Map<String, dynamic>>[
        <String, dynamic>{'id': 'a1', 'name': 'HSBC', 'icon': 'assets/banks/hsbc.png'},
        <String, dynamic>{'id': 'a2', 'name': 'QNB Alahli', 'icon': 'assets/banks/qnb.png'},
      ]),
    });
    final MoneyStore store = MoneyStore();
    await store.load();
    expect(store.auto.byId('hsbc'), isNotNull);
    expect(store.auto.byId('qnb'), isNotNull);
    expect(store.auto.byId('hsbc')!.accountId, 'a1');
    expect(store.auto.byId('qnb')!.accountId, 'a2');
  });

  test('the account he chose is never moved by a later seed', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      MoneyStore.kSession: 'account',
      MoneyStore.kAccounts: jsonEncode(<Map<String, dynamic>>[
        <String, dynamic>{'id': 'a1', 'name': 'HSBC', 'icon': 'assets/banks/hsbc.png'},
        <String, dynamic>{'id': 'a2', 'name': 'HSBC second card', 'icon': 'assets/banks/hsbc.png'},
      ]),
    });
    final MoneyStore store = MoneyStore();
    await store.load();
    store.auto.byId('hsbc')!.accountId = 'a2';
    store.seedAutoBanks();
    expect(store.auto.byId('hsbc')!.accountId, 'a2');
  });
  _existingAccountsTests();
}

// ---- The banks a phone already has, on any path that adopts data ----

void _existingAccountsTests() {
  test('restoring a backup makes the banks its accounts imply', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore s = MoneyStore();
    await s.load();
    s.data.accounts.clear();
    s.data.entries.clear();
    s.auto.banks.clear();
    final String backup = jsonEncode(<String, dynamic>{
      'accounts': <dynamic>[
        <String, dynamic>{'id': 'a1', 'name': 'HSBC', 'kind': 'bank', 'currency': 'EGP'},
        <String, dynamic>{'id': 'a2', 'name': 'Telda', 'kind': 'wallet', 'currency': 'EGP'},
        <String, dynamic>{'id': 'a3', 'name': 'Vodafone Cash', 'kind': 'wallet', 'currency': 'EGP'},
      ],
      'entries': <dynamic>[],
    });
    expect(await s.restoreBackupPayload(backup), isNull);
    expect(s.auto.banks.map((AutoBank b) => b.id), containsAll(<String>['hsbc', 'telda', 'vodafonecash']),
        reason: 'an install that arrived with accounts still shows their banks');
  });
}
