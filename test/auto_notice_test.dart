/// The notice the automation posts when it records something: one per batch,
/// in his language, and silent about old messages.
import 'dart:convert';

import 'package:moneyday/data/auto_notice.dart';
import 'package:moneyday/data/automation.dart';
import 'package:moneyday/data/sms_inbox.dart';
import 'package:moneyday/data/sms_ledger.dart';
import 'package:moneyday/data/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A store holding one CIB account, with the bank the seed makes for it set to
/// read that sender - the state a phone is in once he has added the account.
Future<MoneyStore> _storeWithCib() async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kAccounts: jsonEncode(<Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'acc-cib',
        'name': 'CIB',
        'currency': 'EGP',
        'kind': 'bank',
      },
    ]),
  });
  final MoneyStore store = MoneyStore();
  await store.load();
  store.uiLang = 'en';
  final AutoBank? bank = store.auto.byId('cib');
  if (bank != null) {
    bank.accountId = 'acc-cib';
    if (!bank.senders.contains('CIB')) bank.senders.add('CIB');
  }
  store.sms.held.clear();
  return store;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final List<String> said = <String>[];

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    said.clear();
    AutoNotice.window = const Duration(milliseconds: 1);
    AutoNotice.sink = (String title, String body) => said.add('$title|$body');
    AutoNotice.clear();
  });

  tearDown(() {
    AutoNotice.clear();
    AutoNotice.sink = null;
    AutoNotice.window = const Duration(seconds: 3);
  });

  test('one recording names the merchant, the money and the account', () {
    AutoNotice.queue(
      const Wrote(
        merchant: 'CARREFOUR',
        amount: 486.5,
        currency: 'EGP',
        account: 'CIB',
      ),
      ar: false,
    );
    AutoNotice.flush();
    expect(said.single, 'Recorded: CARREFOUR|486.50 EGP from CIB');
  });

  test(
    'several recordings are one notice, and the count follows Arabic counting',
    () {
      for (int i = 0; i < 3; i++) {
        AutoNotice.queue(
          Wrote(
            merchant: 'SHOP $i',
            amount: 10 + i.toDouble(),
            currency: 'EGP',
            account: 'CIB',
          ),
          ar: true,
        );
      }
      expect(said, isEmpty, reason: 'nothing is said until the batch is whole');
      AutoNotice.flush();
      expect(said.single.split('|').first, 'اتسجلت 3 حركات');
      // Each one on its own line with its account, not joined by dots.
      expect(
        said.single.split('|').last,
        '-SHOP 0 10 EGP · CIB\n-SHOP 1 11 EGP · CIB\n-SHOP 2 12 EGP · CIB',
      );

      AutoNotice.queue(
        const Wrote(merchant: 'A', amount: 1, currency: 'EGP', account: 'CIB'),
        ar: true,
      );
      AutoNotice.queue(
        const Wrote(merchant: 'B', amount: 2, currency: 'EGP', account: 'CIB'),
        ar: true,
      );
      AutoNotice.flush();
      expect(said.last.split('|').first, 'اتسجلت حركتين');
    },
  );

  test('a long batch counts them in the title and lists every one', () {
    for (int i = 0; i < 12; i++) {
      AutoNotice.queue(
        Wrote(merchant: 'S$i', amount: 5, currency: 'EGP', account: 'CIB'),
        ar: false,
      );
    }
    AutoNotice.flush();
    expect(said.single, contains('12 movements recorded'));
    // Nothing summarised away: every one of the twelve is named with its
    // account, because a count with the rest missing read as though the rest
    // had been dropped.
    for (int i = 0; i < 12; i++) {
      expect(said.single, contains('S$i'));
    }
    expect(said.single, isNot(contains('and 9 more')));
    expect(said.single.split('\n').length, 12);
  });

  test('the ingest speaks for a message that just arrived', () async {
    final MoneyStore store = await _storeWithCib();

    final DateTime now = DateTime.now();
    await store.ingestSms(<SmsMessage>[
      SmsMessage(
        address: 'CIB',
        body: 'CIB: Purchase of EGP 486.50 at CARREFOUR on card ending 4821. Available balance EGP 12,340.10',
        date: now.subtract(const Duration(minutes: 2)),
        isOtpOnly: false,
      ),
    ]);
    AutoNotice.flush();
    expect(said.length, 1, reason: 'a message from two minutes ago is news');
    expect(said.single, contains('CARREFOUR'));
    expect(said.single, contains('486.50'));
  });

  test('a sweep of old messages records them without saying a word', () async {
    final MoneyStore store = await _storeWithCib();

    final DateTime now = DateTime.now();
    final List<SmsMessage> old = <SmsMessage>[
      for (int i = 0; i < 5; i++)
        SmsMessage(
          address: 'CIB',
          body:
              'CIB: Purchase of EGP ${100 + i}.00 at SHOP$i on card ending 4821. Available balance EGP 9,000.00',
          date: now.subtract(Duration(days: 2, minutes: i)),
          isOtpOnly: false,
        ),
    ];
    final SmsIngestReport report = await store.ingestSms(old);
    AutoNotice.flush();
    expect(report.written, 5, reason: 'the entries are still written');
    expect(said, isEmpty, reason: 'an import of old messages is not news');
  });

  test('a parked message still speaks when it is written hours later', () async {
    // The phone parks a message while the app is closed and the write happens
    // when he next opens it, which may be the next morning. That is not an
    // import of history: it arrived while he was not looking, and saying
    // nothing about it is exactly the failure he reported.
    final MoneyStore store = await _storeWithCib();

    final SmsIngestReport report = await store.ingestSms(<SmsMessage>[
      SmsMessage(
        address: 'CIB',
        body:
            'CIB: Purchase of EGP 312.00 at METRO on card ending 4821. Available balance EGP 9,000.00',
        date: DateTime.now().subtract(const Duration(hours: 3)),
        isOtpOnly: false,
      ),
    ], parked: true);
    AutoNotice.flush();
    expect(report.written, 1);
    expect(said.length, 1, reason: 'three hours old, still news: it was parked');
    expect(said.single, contains('METRO'));
  });

  test('the same message swept from the inbox is still quiet', () async {
    final MoneyStore store = await _storeWithCib();

    await store.ingestSms(<SmsMessage>[
      SmsMessage(
        address: 'CIB',
        body:
            'CIB: Purchase of EGP 312.00 at METRO on card ending 4821. Available balance EGP 9,000.00',
        date: DateTime.now().subtract(const Duration(hours: 3)),
        isOtpOnly: false,
      ),
    ]);
    AutoNotice.flush();
    expect(said, isEmpty, reason: 'a sweep of the inbox is quiet about the past');
  });

  test('a message with nowhere to go says nothing', () async {
    // No accounts at all: the only case that still holds a message rather than
    // recording it. A sender that is merely unknown is written and marked.
    final MoneyStore store = await _storeWithCib();
    store.data.accounts.clear();

    final SmsIngestReport report = await store.ingestSms(<SmsMessage>[
      SmsMessage(
        address: 'MYSTERYBANK',
        body: 'MYSTERYBANK: card used for EGP 300.00 at SOME SHOP',
        date: DateTime.now().subtract(const Duration(minutes: 1)),
        isOtpOnly: false,
      ),
    ]);
    AutoNotice.flush();
    expect(report.held, 1);
    expect(said, isEmpty, reason: 'a held message is not a recording');
  });
}
