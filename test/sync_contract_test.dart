/// The four promises, as tests.
///
/// His words: whatever he does is saved and synced; log out and back in and his
/// data is there; uninstall and reinstall and his data is there up to the
/// latest; open the web and his data is there. Everything lives on the account,
/// and the phone is only a screen.
///
/// These test the sync layer rather than the network: the payloads, the merge
/// and the guard are what decide whether those four hold. A test that needs a
/// real request would be a test of the network, not of the promise.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The account as the web app holds it: array rows, the shape his document has
/// had since the first day.
Map<String, dynamic> webAccount() => <String, dynamic>{
  'settings': <String, dynamic>{
    'monthStart': 25,
    'theme': 'dark',
    'cur': 'EGP',
  },
  'accounts': <dynamic>[
    <dynamic>[1, 'Cash', 'cash', 130000],
    <dynamic>[2, 'HSBC', 'bank', 124],
  ],
  'entries': <dynamic>[
    <dynamic>[
      1,
      20261210,
      0,
      4650,
      'groceries',
      '1',
      '',
      '',
      'Carrefour',
      '12:10',
    ],
    <dynamic>[2, 20261211, 0, 5000, 'coffee', '2', '', '', 'Costa', '09:30'],
  ],
  'categories': <dynamic>[
    <String, dynamic>{'id': 'life', 'en': 'Life', 'ar': 'معيشة'},
    <String, dynamic>{
      'id': 'groceries',
      'en': 'Groceries',
      'ar': 'بقالة',
      'g': 'life',
    },
    <String, dynamic>{
      'id': 'coffee',
      'en': 'Coffee',
      'ar': 'قهوة',
      'g': 'life',
    },
  ],
};

Future<MoneyStore> phoneWith({Map<String, dynamic>? local}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  if (local != null) {
    s.data = MoneyStore.fromPayload(local);
  }
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('1. a change made on the phone reaches the account and survives signing out and back in', () async {
    final MoneyStore phone = await phoneWith();
    phone.data = MoneyStore.fromPayload(webAccount());
    phone.accountToken = 'token';
    await phone.upsertEntry(
      Entry(
        id: '900',
        date: '2026-12-17',
        amount: 88.5,
        type: 'out',
        categoryId: 'coffee',
        accountId: '1',
        merchant: 'Seated',
        month: '2026-12',
        time: '16:05',
      ),
    );

    // What the save sends: his rows plus the new one, merged with the account.
    final Map<String, dynamic> sent = mergePayload(
      phone.localPayloadForAccount(),
      decodePayload(webAccount()),
      settingsChanged: phone.settingsChanged,
    );
    expect(
      shrinkRefusal(
        sent,
        decodePayload(webAccount()),
        settingsChanged: phone.settingsChanged,
      ),
      isNull,
    );

    // Sign out, sign in: a store that starts from nothing and reads the account.
    final MoneyStore after = await phoneWith();
    after.data = MoneyStore.fromPayload(
      mergePayload(<String, dynamic>{}, sent),
    );
    final Entry? back = after.data.entries
        .where((Entry e) => e.id == '900')
        .firstOrNull;
    expect(back, isNotNull, reason: 'the row he added is on the account');
    expect(back!.amount, 88.5);
    expect(after.data.entries.length, 3);
  });

  test('2. a fresh install with nothing stored shows the account, not defaults and not an empty ledger', () async {
    final MoneyStore fresh = await phoneWith();
    expect(
      fresh.data.accounts,
      isEmpty,
      reason: 'the store starts with nothing on a new phone',
    );

    // What the app does on a fresh install: read the account, merge, draw it.
    final Map<String, dynamic> merged = mergePayload(
      fresh.localPayloadForAccount(),
      decodePayload(webAccount()),
      settingsChanged: fresh.settingsChanged,
    );
    final MoneyData shown = MoneyStore.fromPayload(merged);
    expect(
      shown.accounts.length,
      2,
      reason: 'his accounts, not an empty screen',
    );
    expect(shown.entries.length, 2, reason: 'his entries');
    expect(
      shown.settings.monthStart,
      25,
      reason: 'his period, not the calendar-month default',
    );
    expect(shown.settings.currency, 'EGP');
  });

  test('3. an older or smaller device copy never goes over the account', () {
    final Map<String, dynamic> account = decodePayload(webAccount());

    // Older: the phone never had the second account or the second entry.
    final Map<String, dynamic> older = <String, dynamic>{
      'settings': <String, dynamic>{'monthStart': 1},
      'accounts': <dynamic>[
        <dynamic>[1, 'Cash', 'cash', 13000],
      ],
      'entries': <dynamic>[
        <dynamic>[
          1,
          20261210,
          0,
          4650,
          'groceries',
          '1',
          '',
          '',
          'Carrefour',
          '12:10',
        ],
      ],
      'categories': <dynamic>[],
    };
    expect(shrinkRefusal(older, account), isNotNull);

    // Smaller, in the exact shape that destroyed his ledger today.
    final Map<String, dynamic> today = <String, dynamic>{
      'accounts': <dynamic>[
        <dynamic>[1, 'Cash', 'cash', 0],
      ],
      'entries': <dynamic>[
        for (int i = 1; i <= 2; i++)
          <dynamic>[i, 20261129, 0, 100, 'other', '1', '', '', 'x', '10:00'],
      ],
      'settings': <String, dynamic>{'monthStart': 1},
    };
    expect(shrinkRefusal(today, account), isNotNull);

    // And the merge itself never drops a row the account has.
    final Map<String, dynamic> merged = mergePayload(older, account);
    expect(
      (merged['accounts'] as List<dynamic>).length,
      2,
      reason:
          'his two accounts, whichever shape they arrive in: ${merged['accounts']}',
    );
    expect((merged['entries'] as List<dynamic>).length, 2);
    expect((merged['settings'] as Map<String, dynamic>)['monthStart'], 25);
  });

  test('4. the web and the app read the same document, so a row added in either shows in both', () async {
    // A row the app adds, read back through the payload the account stores.
    final MoneyStore phone = await phoneWith();
    phone.data = MoneyStore.fromPayload(webAccount());
    await phone.upsertEntry(
      Entry(
        id: '901',
        date: '2026-12-18',
        amount: 12,
        type: 'out',
        categoryId: 'coffee',
        accountId: '1',
        merchant: 'From the phone',
        month: '2026-12',
        time: '09:00',
      ),
    );
    final Map<String, dynamic> payload = mergePayload(
      phone.localPayloadForAccount(),
      decodePayload(webAccount()),
    );
    final MoneyData asWebWouldRead = MoneyStore.fromPayload(payload);
    expect(
      asWebWouldRead.entries.any((Entry e) => e.merchant == 'From the phone'),
      isTrue,
    );

    // A row the web adds, read by the app: an array row the app has never seen.
    final Map<String, dynamic> withWebRow = decodePayload(webAccount());
    (withWebRow['entries'] as List<dynamic>).add(<dynamic>[
      902,
      20261219,
      0,
      700,
      'coffee',
      '1',
      '',
      '',
      'From the web',
      '11:00',
    ]);
    final MoneyData asAppReads = MoneyStore.fromPayload(
      mergePayload(<String, dynamic>{}, withWebRow),
    );
    final Entry? fromWeb = asAppReads.entries
        .where((Entry e) => e.id == '902')
        .firstOrNull;
    expect(fromWeb, isNotNull, reason: 'a web row is an entry here too');
    expect(fromWeb!.merchant, 'From the web');
    expect(
      fromWeb.amount,
      7.0,
      reason: 'the web stores piastres, so 700 is 7.00',
    );
    expect(fromWeb.accountId, '1');
  });
}
