/// What an automation entry looks like when it lands.
///
/// Two rules the app holds everywhere else: every entry carries a category, and
/// the note is the description, not the bank's whole message with his account
/// number inside it. The imported salary broke both.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/automation.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/sms_inbox.dart';
import 'package:moneyday/data/sms_ledger.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kAccounts: jsonEncode(<Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'acc-hsbc',
        'name': 'HSBC',
        'currency': 'EGP',
        'kind': 'bank',
      },
    ]),
  });
  final MoneyStore store = MoneyStore();
  await store.load();
  store.uiLang = 'en';
  store.data.categories = <Category>[
    Category(id: 'income', en: 'Income', ar: 'الدخل'),
    Category(id: 'salary', en: 'Salary', ar: 'المرتب', group: 'income'),
    Category(id: 'other-income', en: 'Other income', ar: 'دخل تاني', group: 'income'),
    Category(id: 'life', en: 'Life', ar: 'الحياة'),
    Category(id: 'other', en: 'Other', ar: 'أخرى', group: 'life'),
  ];
  final AutoBank? bank = store.auto.byId('hsbc');
  if (bank != null) {
    bank.accountId = 'acc-hsbc';
    if (!bank.senders.contains('HSBC')) bank.senders.add('HSBC');
  }
  store.sms.held.clear();
  return store;
}

const String _salary =
    'From HSBC: 22DEC26 Salary to 014-328***-001 EGP 23,923.00+ '
    'Your available balance is EGP 23,924.24';

void main() {
  test('a salary credit lands in an income category, never naked', () async {
    final MoneyStore store = await _store();
    await store.ingestSms(<SmsMessage>[
      SmsMessage(
        address: 'HSBC',
        body: _salary,
        date: DateTime.now().subtract(const Duration(minutes: 1)),
        isOtpOnly: false,
      ),
    ]);
    final Entry row = store.data.entries.last;
    expect(row.type, 'in');
    expect(
      row.categoryId,
      isNotEmpty,
      reason: 'an entry without a category breaks the model the page enforces',
    );
    expect(row.categoryId, 'salary', reason: 'the message says Salary');
  });

  test('a credit that names nothing still lands in an income category',
      () async {
    final MoneyStore store = await _store();
    await store.ingestSms(<SmsMessage>[
      SmsMessage(
        address: 'HSBC',
        body: 'From HSBC: EGP 500.00+ credited to your account 014-328***-001',
        date: DateTime.now().subtract(const Duration(minutes: 1)),
        isOtpOnly: false,
      ),
    ]);
    final Entry row = store.data.entries.last;
    expect(row.categoryId, isNotEmpty);
    expect(row.categoryId, 'other-income');
  });

  test('the note keeps the message, and the merchant is the clean name',
      () async {
    // He asked for the bank's own words on the row so he can see where it came
    // from. The description keeps them; the merchant is the parsed name.
    final MoneyStore store = await _store();
    await store.ingestSms(<SmsMessage>[
      SmsMessage(
        address: 'HSBC',
        body: _salary,
        date: DateTime.now().subtract(const Duration(minutes: 1)),
        isOtpOnly: false,
      ),
    ]);
    final Entry row = store.data.entries.last;
    expect(row.description, _salary);
    expect(row.merchant.toLowerCase(), 'salary');
  });

  test('a message the phone parked is written even with the line at now',
      () async {
    // The failure he photographed: one message waiting, none recorded, and no
    // error. The history gate compares the message's date with the moment
    // automation was armed, and a fresh process arms it to *now* - so the
    // message that had just arrived was a few seconds older than the line and
    // was skipped in silence.
    final MoneyStore store = await _store();
    store.sms.armedAt = null;
    final SmsIngestReport report = await store.ingestSms(<SmsMessage>[
      SmsMessage(
        address: 'HSBC',
        body: _salary,
        date: DateTime.now().subtract(const Duration(seconds: 5)),
        isOtpOnly: false,
      ),
    ], fromInbox: true, parked: true);
    expect(report.written, 1);
    expect(store.data.entries.length, 1);
  });

  test('the same message swept from the inbox is still history', () async {
    final MoneyStore store = await _store();
    store.sms.armedAt = null;
    final SmsIngestReport report = await store.ingestSms(<SmsMessage>[
      SmsMessage(
        address: 'HSBC',
        body: _salary,
        date: DateTime.now().subtract(const Duration(seconds: 5)),
        isOtpOnly: false,
      ),
    ], fromInbox: true);
    expect(report.written, 0, reason: 'a sweep is quiet about the past');
  });

  test('an imported InstaPay transfer gets the fee a live one gets', () async {
    // The import used to be a second writer: it built the row itself, so the
    // fee rule he taught never ran on an imported message and the row landed
    // without a category. It goes through the reader's own ingest now.
    addTearDown(() => MoneyStore.instapayFeeRate = 0.001);
    MoneyStore.instapayFeeRate = 0.001;
    final MoneyStore store = await _store();
    store.data.accounts[0] = Account(
      id: 'acc-hsbc',
      name: 'HSBC',
      currency: 'EGP',
      kind: 'bank',
      addInstapayFee: true,
    );
    final AutoBank bank = store.auto.ensure('qnb', en: 'QNB');
    bank.accountId = 'acc-hsbc';
    bank.sms = true;
    bank.senders.add('QNB');

    const String body =
        'IPN transfer sent with amount of EGP 1.00 from 1153 on 22/12 at '
        '01:12 AM. Ref# 0d873ea8.';
    final SmsMessage msg = SmsMessage(
      address: 'QNB',
      body: body,
      date: DateTime(2026, 12, 22, 1, 12),
      isOtpOnly: false,
    );
    final int written = await store.commitImport(<ImportCandidate>[
      ImportCandidate(
        message: msg,
        amount: 1,
        outgoing: true,
        when: DateTime(2026, 12, 22, 1, 12),
        date: '2026-12-22',
        accountId: 'acc-hsbc',
        merchant: '',
        bankName: 'QNB',
        dedupeKey: 'k',
        dup: false,
        noAccount: false,
      ),
    ]);
    expect(written, 1);
    expect(store.data.entries.length, 2, reason: 'the transfer and its fee');
    final Entry fee = store.data.entries.last;
    expect(fee.merchant, 'InstaPay fee');
    expect(fee.source, startsWith('sms|fee|'));
    for (final Entry e in store.data.entries) {
      expect(e.categoryId, isNotEmpty, reason: 'no row lands uncategorised');
    }
  });
}
