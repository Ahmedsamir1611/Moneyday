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
  'settings': <String, dynamic>{
    'monthStart': 25,
    'theme': 'dark',
    'cur': 'EGP',
  },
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
    expect(
      refused,
      isNotNull,
      reason: '0.1.27 wrote this payload and destroyed six accounts and sixty-one entries',
    );
    expect(refused, contains('account'));
  });

  test('a payload that keeps every account but loses entries is refused', () {
    final Map<String, dynamic> remote = hisAccount();
    final Map<String, dynamic> phone = thePhoneCopy()
      ..['accounts'] = <dynamic>[for (int i = 1; i <= 7; i++) account(i)];
    final String? refused = shrinkRefusal(phone, remote);
    expect(refused, isNotNull);
    expect(refused, contains('entr'));
  });

  test(
    'an account he deleted on this device is allowed to leave the account',
    () {
      final Map<String, dynamic> remote = hisAccount();
      // What his own delete sends: the account copy without a1, and the removal
      // recorded here.
      final Map<String, dynamic> afterDelete = <String, dynamic>{
        'accounts': <dynamic>[for (int i = 2; i <= 7; i++) account(i)],
        'entries': <dynamic>[for (int i = 1; i <= 71; i++) entry(i)],
        'settings': <String, dynamic>{
          'monthStart': 25,
          'theme': 'dark',
          'cur': 'EGP',
        },
        'categories': <dynamic>[],
      };
      expect(
        shrinkRefusal(afterDelete, remote),
        isNotNull,
        reason: 'without the record of his action this is exactly the destructive shape',
      );
      final Map<String, Set<String>> his = <String, Set<String>>{
        'accounts': <String>{'1'},
      };
      expect(shrinkRefusal(afterDelete, remote, removed: his), isNull);
      final Map<String, dynamic> sent = applyRemovals(
        mergePayload(afterDelete, remote),
        his,
      );
      expect(
        (sent['accounts'] as List<dynamic>).length,
        6,
        reason: 'six remain, and a1 is gone as he asked',
      );
    },
  );

  test('entries he deleted from Activity go through, and only those', () {
    final Map<String, dynamic> remote = hisAccount();
    final Map<String, dynamic> afterDelete = <String, dynamic>{
      'accounts': <dynamic>[for (int i = 1; i <= 7; i++) account(i)],
      'entries': <dynamic>[
        for (int i = 1; i <= 71; i++)
          if (i != 3) entry(i),
      ],
      'settings': <String, dynamic>{
        'monthStart': 25,
        'theme': 'dark',
        'cur': 'EGP',
      },
      'categories': <dynamic>[],
    };
    final Map<String, Set<String>> his = <String, Set<String>>{
      'entries': <String>{'3'},
    };
    expect(shrinkRefusal(afterDelete, remote, removed: his), isNull);
    final Map<String, dynamic> sent = applyRemovals(
      mergePayload(afterDelete, remote),
      his,
    );
    final Set<String> ids = <String>{
      for (final dynamic row in (sent['entries'] as List<dynamic>))
        '${(row as Map<String, dynamic>)['id']}',
    };
    expect(ids.contains('3'), isFalse, reason: 'the one he deleted is gone');
    expect(
      ids.contains('5'),
      isTrue,
      reason: 'the ones he did not delete are untouched',
    );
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
    expect(
      (merged['settings'] as Map<String, dynamic>)['monthStart'],
      25,
      reason: 'the account holds 25, and this phone never changed it',
    );
    expect(
      (merged['accounts'] as List<dynamic>).length,
      7,
      reason: 'the phone row is his row 1 in the other shape, so it is recognised, not duplicated',
    );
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
    expect(
      shrinkRefusal(merged, remote, settingsChanged: <String>{'monthStart'}),
      isNull,
    );
  });

  test('deleting a category he asked to delete is not blocked', () {
    final Map<String, dynamic> remote = hisAccount();
    final Map<String, dynamic> before = mergePayload(<String, dynamic>{
      'categories': <dynamic>[
        <String, dynamic>{'id': 'bills', 'en': 'Bills', 'ar': 'فواتير'},
      ],
    }, remote);
    // The account's categories are the base now, so the delete travels as its
    // own list rather than as "whatever the device happens to hold".
    final Map<String, dynamic> merged = mergePayload(
      <String, dynamic>{
        'categories': <dynamic>[
          <String, dynamic>{'id': 'bills', 'en': 'Bills', 'ar': 'فواتير'},
        ],
      },
      remote,
      removedCategories: <String>{'bills'},
    );
    final List<dynamic> cats = merged['categories'] as List<dynamic>;
    expect(
      cats.length,
      (before['categories'] as List<dynamic>).length - 1,
      reason: 'the one he deleted is gone, the rest are kept',
    );
    for (final dynamic c in cats) {
      expect('${(c as Map<String, dynamic>)['id']}', isNot('bills'));
    }
    expect(shrinkRefusal(merged, remote), isNull);
  });

  test('an account row in the web shape counts as present, so a shape change is not a deletion', () {
    final Map<String, dynamic> remote = <String, dynamic>{
      'accounts': <dynamic>[
        <dynamic>[1, 'Cash', 'cash', 0],
      ],
      'entries': <dynamic>[for (int i = 1; i <= 3; i++) entry(i)],
    };
    final Map<String, dynamic> merged = mergePayload(<String, dynamic>{
      'accounts': <dynamic>[account(1)],
      'entries': <dynamic>[for (int i = 1; i <= 3; i++) entry(i)],
    }, remote);
    expect(shrinkRefusal(merged, remote), isNull);
  });
}
