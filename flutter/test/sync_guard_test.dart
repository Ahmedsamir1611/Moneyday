/// The write guard: a device copy may add to the account, never subtract from it.
///
/// What this covers: 0.1.27 sent a device copy holding one account and ten
/// entries over an account holding seven accounts and seventy-one entries. The
/// merge united rows, but nothing compared the result with what the account
/// already had, so a smaller payload was written without a word. These tests
/// fail on that build.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/sync.dart';

Map<String, dynamic> account(int id) => <String, dynamic>{
  'id': '$id',
  'name': 'Account $id',
  'opening': 100.0,
  'kind': 'bank',
};

Map<String, dynamic> entry(int id) => <String, dynamic>{
  'id': id,
  'd': '2026-12-10',
  'a': 25.0,
  't': 'out',
};

/// The account as it was: seven accounts, seventy-one entries, his settings.
Map<String, dynamic> hisAccount() => <String, dynamic>{
  'accounts': <dynamic>[for (int i = 1; i <= 7; i++) account(i)],
  'entries': <dynamic>[for (int i = 1; i <= 71; i++) entry(i)],
  'settings': <String, dynamic>{'monthStart': 25, 'theme': 'dark', 'cur': 'EGP'},
  'categories': <dynamic>[
    <String, dynamic>{'id': 'food', 'en': 'Food', 'ar': 'أكل'},
  ],
};

/// The device copy 0.1.27 wrote: the web-era Cash row and ten entries.
Map<String, dynamic> thePhoneCopy() => <String, dynamic>{
  'accounts': <dynamic>[
    <dynamic>[1, 'Cash', 'cash', 0],
  ],
  'entries': <dynamic>[for (int i = 1; i <= 10; i++) entry(i)],
  'settings': <String, dynamic>{'monthStart': 1, 'theme': 'dark', 'cur': 'EGP'},
  'categories': <dynamic>[
    <String, dynamic>{'id': 'food', 'en': 'Food', 'ar': 'أكل'},
  ],
};

void main() {
  test('a smaller ledger is refused instead of written over the account', () {
    final Map<String, dynamic> remote = hisAccount();
    // The payload 0.1.27 actually sent: the device copy on its own, because the
    // read had come back empty. This is the write the guard has to stop.
    final String? refused = shrinkRefusal(thePhoneCopy(), remote);
    expect(refused, isNotNull, reason: '0.1.27 wrote this payload and destroyed six accounts and sixty-one entries');
    expect(refused, contains('account'));
  });

  test('a payload that keeps every account but loses entries is refused', () {
    final Map<String, dynamic> remote = hisAccount();
    final Map<String, dynamic> phone = thePhoneCopy()
      ..['accounts'] = <dynamic>[for (int i = 1; i <= 7; i++) account(i)];
    final String? refused = shrinkRefusal(phone, remote);
    expect(refused, isNotNull);
    expect(refused, contains('entry'));
  });



  test('a save that only adds rows is allowed', () {
    final Map<String, dynamic> remote = hisAccount();
    final Map<String, dynamic> local = <String, dynamic>{
      'accounts': <dynamic>[account(1), account(8)],
      'entries': <dynamic>[entry(72)],
    };
    final Map<String, dynamic> merged = mergePayload(local, remote);
    expect(shrinkRefusal(merged, remote), isNull);
    expect((merged['accounts'] as List<dynamic>).length, 8);
    expect((merged['entries'] as List<dynamic>).length, 72);
  });

  test('a setting the account holds is not rewritten by a phone that never changed it', () {
    final Map<String, dynamic> remote = hisAccount();
    final Map<String, dynamic> merged = mergePayload(thePhoneCopy(), remote);
    expect((merged['settings'] as Map<String, dynamic>)['monthStart'], 25,
        reason: 'the account holds 25, and this phone never changed it');
    expect((merged['accounts'] as List<dynamic>).length, 8,
        reason: 'the union keeps his seven and adds the phone row; nothing is lost');
  });

  test('a setting he changed on this device is sent, and the guard lets it through', () {
    final Map<String, dynamic> remote = hisAccount();
    final Map<String, dynamic> local = <String, dynamic>{
      'accounts': <dynamic>[for (int i = 1; i <= 7; i++) account(i)],
      'entries': <dynamic>[for (int i = 1; i <= 71; i++) entry(i)],
      'settings': <String, dynamic>{'monthStart': 1},
    };
    final Map<String, dynamic> merged = mergePayload(
      local,
      remote,
      settingsChanged: <String>{'monthStart'},
    );
    expect((merged['settings'] as Map<String, dynamic>)['monthStart'], 1);
    expect(shrinkRefusal(merged, remote, settingsChanged: <String>{'monthStart'}), isNull);
  });

  test('deleting a category he asked to delete is not blocked', () {
    final Map<String, dynamic> remote = hisAccount();
    final Map<String, dynamic> merged = mergePayload(
      <String, dynamic>{
        'categories': <dynamic>[
          <String, dynamic>{'id': 'bills', 'en': 'Bills', 'ar': 'فواتير'},
        ],
      },
      remote,
    );
    expect((merged['categories'] as List<dynamic>).length, 1,
        reason: 'categories belong to the device now, so his delete lands');
    expect(shrinkRefusal(merged, remote), isNull);
  });

  test('an account row in the web shape counts as present, so a shape change is not a deletion', () {
    final Map<String, dynamic> remote = <String, dynamic>{
      'accounts': <dynamic>[
        <dynamic>[1, 'Cash', 'cash', 0],
      ],
      'entries': <dynamic>[for (int i = 1; i <= 3; i++) entry(i)],
    };
    final Map<String, dynamic> merged = mergePayload(
      <String, dynamic>{
        'accounts': <dynamic>[account(1)],
        'entries': <dynamic>[for (int i = 1; i <= 3; i++) entry(i)],
      },
      remote,
    );
    expect(shrinkRefusal(merged, remote), isNull);
  });
}
