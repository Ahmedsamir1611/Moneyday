import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/sms_inbox.dart';
import 'package:moneyday/data/sms_ledger.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One transaction must never become two entries, however many messages carry
/// it: the same text delivered twice, and two senders (a wallet and a bank)
/// describing the same purchase.
Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kSession: 'account',
    MoneyStore.kAccounts: jsonEncode(<Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'a1',
        'name': 'CIB',
        'icon': 'assets/banks/cib.png',
      },
    ]),
  });
  final MoneyStore store = MoneyStore();
  await store.load();
  store.auto.byId('cib')!.senders.addAll(<String>['CIB', 'Telda']);
  return store;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the same message twice in one import is one candidate', () async {
    final MoneyStore store = await _store();
    final DateTime now = DateTime.now();
    final List<SmsMessage> batch = <SmsMessage>[
      SmsMessage(
        address: 'CIB',
        body: 'CIB: Purchase of EGP 250.00 at SPINNEYS on 14/12/2026.',
        date: now,
        isOtpOnly: false,
      ),
      SmsMessage(
        address: 'CIB',
        body: 'CIB: Purchase of EGP 250.00 at SPINNEYS on 14/12/2026.',
        date: now,
        isOtpOnly: false,
      ),
    ];
    final List<ImportCandidate> got = store.scanImport(batch);
    expect(got.length, 1);
  });

  test(
    'a wallet and a bank describing one purchase is one candidate',
    () async {
      final MoneyStore store = await _store();
      final DateTime now = DateTime.now();
      final List<SmsMessage> batch = <SmsMessage>[
        // Two minutes apart: the wallet pushes first, the bank's text follows.
        SmsMessage(
          address: 'Telda',
          body: 'Telda: EGP 250.00 at SPINNEYS on 14/12/2026.',
          date: now,
          isOtpOnly: false,
        ),
        SmsMessage(
          address: 'CIB',
          body: 'CIB: Purchase of EGP 250.00 at SPINNEYS on 14/12/2026.',
          date: now.add(const Duration(minutes: 2)),
          isOtpOnly: false,
        ),
      ];
      final List<ImportCandidate> got = store.scanImport(batch);
      expect(got.length, 1);
    },
  );

  test('two real purchases of the same amount on one day both stay', () async {
    final MoneyStore store = await _store();
    final DateTime now = DateTime.now();
    final List<SmsMessage> batch = <SmsMessage>[
      SmsMessage(
        address: 'CIB',
        body: 'CIB: Purchase of EGP 250.00 at SPINNEYS on 14/12/2026.',
        date: now,
        isOtpOnly: false,
      ),
      SmsMessage(
        address: 'CIB',
        body: 'CIB: Purchase of EGP 250.00 at CARREFOUR on 14/12/2026.',
        date: now.add(const Duration(minutes: 40)),
        isOtpOnly: false,
      ),
    ];
    final List<ImportCandidate> got = store.scanImport(batch);
    expect(got.length, 2);
  });

  test(
    'two shops, same day, same amount, same sender are two purchases',
    () async {
      // The web's identity for a transaction is date + direction + amount +
      // account, with the merchant out of it: the parent ruled that this is the
      // key that has been in his hands, and that the reference number is what
      // tells two same-shaped purchases apart. This test used to assert the
      // merchant-separated behaviour; it now asserts the web's.
      final MoneyStore store = await _store();
      final DateTime now = DateTime.now();
      await store.ingestSms(<SmsMessage>[
        SmsMessage(
          address: 'CIB',
          body: 'CIB: Purchase of EGP 250.00 at SPINNEYS on 14/12/2026.',
          date: now,
          isOtpOnly: false,
        ),
        SmsMessage(
          address: 'CIB',
          body: 'CIB: Purchase of EGP 250.00 at CARREFOUR on 14/12/2026.',
          date: now,
          isOtpOnly: false,
        ),
      ]);
      expect(
        store.data.entries.length,
        2,
        reason: 'two shops are two purchases, even at the same price',
      );
    },
  );

  test('a reference number tells two same-shaped purchases apart', () async {
    final MoneyStore store = await _store();
    final DateTime now = DateTime.now();
    await store.ingestSms(<SmsMessage>[
      SmsMessage(
        address: 'CIB',
        body: 'CIB: Purchase of EGP 250.00 at SPINNEYS ref 8841 on 14/12/2026.',
        date: now,
        isOtpOnly: false,
      ),
      SmsMessage(
        address: 'CIB',
        body:
            'CIB: Purchase of EGP 250.00 at CARREFOUR ref 8842 on 14/12/2026.',
        date: now,
        isOtpOnly: false,
      ),
    ]);
    expect(
      store.data.entries.length,
      2,
      reason: 'two different references are two purchases',
    );
  });

  test('the held list still collapses the same text twice', () async {
    final MoneyStore store = await _store();
    final DateTime now = DateTime.now();
    await store.ingestSms(<SmsMessage>[
      SmsMessage(
        address: 'CIB',
        body: 'CIB: Purchase of EGP 250.00 at SPINNEYS on 14/12/2026.',
        date: now,
        isOtpOnly: false,
      ),
      SmsMessage(
        address: 'CIB',
        body: 'CIB: Purchase of EGP 250.00 at SPINNEYS on 14/12/2026.',
        date: now,
        isOtpOnly: false,
      ),
    ]);
    expect(store.data.entries.length, 1);
  });
}
