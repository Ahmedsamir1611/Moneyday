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

  test('an imported IPN transfer to a wallet is money spent, with its fee', () async {
    // Three things the import used to get wrong, all of them because it was a
    // second writer that built the row by hand: it wrote a transfer as an
    // expense, it wrote it with no category, and it never ran the fee rule. It
    // reads through the reader now, and this is the message he photographed.
    addTearDown(() => MoneyStore.instapayFeeRate = 0.001);
    MoneyStore.instapayFeeRate = 0.001;
    final MoneyStore store = await _store();
    store.data.categories.addAll(<Category>[
      Category(id: 'transfer', en: 'Transfer', ar: 'تحويل', group: 'life'),
      Category(id: 'fees', en: 'Fees', ar: 'رسوم', group: 'life'),
    ]);
    store.data.accounts[0] = Account(
      id: 'acc-hsbc',
      name: 'QNB',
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
    // The import list itself, so the reader - not this test - decides what kind
    // of message this is.
    final List<ImportCandidate> list = store.scanImport(<SmsMessage>[msg]);
    expect(list.length, 1);
    final ImportCandidate c = list.single;
    expect(c.transfer, isTrue, reason: 'the reader read it as a movement');
    expect(c.dup, isFalse);
    expect(c.merchant, contains('QNB'));

    expect(await store.commitImport(<ImportCandidate>[c]), 1);
    expect(store.data.entries.length, 2, reason: 'the transfer and its fee');
    final Entry xfer = store.data.entries.first;
    // The other end is a wallet number, not one of his accounts, so the money
    // was spent. It is still filed under Transfer and it counts as spending.
    expect(xfer.type, 'out', reason: 'a wallet number is not an account of his');
    expect(xfer.categoryId, isNotEmpty);
    // The message named no merchant, and a row does not invent one: the bank
    // it came from is the account line, not the merchant.
    expect(xfer.merchant, isEmpty);
    expect(xfer.description, body, reason: 'the bank words stay in the note');
    final Entry fee = store.data.entries.last;
    expect(fee.merchant, 'InstaPay fee');
    expect(fee.amount, 0.5);
    expect(fee.type, 'out');
    expect(fee.source, startsWith('sms|fee|'));
    expect(fee.categoryId, isNotEmpty, reason: 'a fee is filed under Fees');
    for (final Entry e in store.data.entries) {
      expect(e.categoryId, isNotEmpty, reason: 'no row lands uncategorised');
    }
    // The same message offered again writes nothing: one transaction, one row.
    expect(await store.commitImport(<ImportCandidate>[c]), 0);
    expect(store.data.entries.length, 2);
  });

  test('an imported salary keeps the period the cycle gives it', () async {
    final MoneyStore store = await _store();
    store.data.settings = store.data.settings.copyWith(monthStart: 25);
    final List<ImportCandidate> list = store.scanImport(<SmsMessage>[
      SmsMessage(
        address: 'HSBC',
        body: _salary,
        date: DateTime(2026, 12, 22, 9, 0),
        isOtpOnly: false,
      ),
    ]);
    expect(list.length, 1);
    expect(await store.commitImport(list), 1);
    final Entry e = store.data.entries.single;
    // 22 December under a cycle that starts on the 25th is the period named
    // November. Writing "2026-12" put the row in a period Analysis never read.
    expect(e.month, '2026-11');
    expect(e.categoryId, isNotEmpty);
  });
}
