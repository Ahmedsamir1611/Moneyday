/// The automation's model, asserted rather than eyeballed.
///
/// What is being checked is the behaviour the parent asked for: a sender never
/// seen before makes its own account from the message, a message it reads is
/// written with no confirmation, a message it cannot read is held, and a name
/// he corrected is never overwritten by the next message.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/sms_inbox.dart';
import 'package:moneyday/data/sms_ledger.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

SmsMessage msg(String sender, String body, {DateTime? at}) => SmsMessage(
      address: sender,
      body: body,
      date: at ?? DateTime(2026, 12, 15, 19, 40),
      isOtpOnly: false,
    );

Future<MoneyStore> freshStore() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  s.data.accounts.clear();
  s.data.entries.clear();
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a message naming a card lands on the card by its last four', () async {
    final MoneyStore s = await freshStore();
    s.data.accounts.add(Account(
        id: 'card1', name: 'HSBC Credit Card', kind: 'card', limit: 20000, keys: <String>['4821']));
    final SmsIngestReport r = await s.ingestSms(<SmsMessage>[
      msg('HSBC', 'HSBC: Purchase of EGP 300.00 at AMAZON on card ending 4821.'),
    ]);
    expect(r.written, 1);
    expect(s.data.accounts.length, 1, reason: 'the card it names, not a second account');
    expect(s.data.entries.single.accountId, 'card1');
    final Account card = s.data.accountOf('card1')!;
    expect(card.keys, <String>['4821']);
    expect(s.data.cardOwed(card), 300);
  });

  test('a sender attached from the account end is the same join', () async {
    final MoneyStore s = await freshStore();
    s.data.accounts.add(Account(id: 'hsbc', name: 'HSBC', kind: 'bank'));
    await s.linkSender('HSBC', 'hsbc');
    expect(s.sendersFor('hsbc'), <String>['hsbc'], reason: 'the ledger keeps senders normalised');
    final SmsIngestReport r = await s.ingestSms(<SmsMessage>[
      msg('HSBC', 'HSBC: Purchase of EGP 75.00 at UBER.'),
    ]);
    expect(r.written, 1);
    expect(s.data.accounts.length, 1, reason: 'no second account: it is the linked one');
    expect(s.data.entries.single.accountId, 'hsbc');
  });

  test('an account made from a message keeps the last four it named', () async {
    final MoneyStore s = await freshStore();
    await s.ingestSms(<SmsMessage>[
      msg('HSBC', 'HSBC: Purchase of EGP 120.00 at UBER on card ending 9032.'),
    ]);
    expect(s.data.accounts.single.keys, <String>['9032']);
    expect(s.data.accounts.length, 1);
  });

  test('a sender never seen before makes its own account, named from the message', () async {
    final MoneyStore s = await freshStore();
    final SmsIngestReport r = await s.ingestSms(<SmsMessage>[
      msg('CIB', 'CIB: Purchase of EGP 486.50 at CARREFOUR on card ending 4821.'),
    ]);

    expect(r.written, 1);
    expect(r.held, 0);
    expect(s.data.accounts.length, 1, reason: 'one sender, one account');
    final Account made = s.data.accounts.single;
    expect(made.name, 'CIB', reason: 'the name comes from the message');
    expect(made.kind, 'bank');
    expect(s.sms.sources.single.accountId, made.id);

    final Entry e = s.data.entries.single;
    expect(e.amount, 486.50);
    expect(e.type, 'out');
    expect(e.accountId, made.id, reason: 'the entry goes into the account the sender made');
    expect(e.merchant.toUpperCase(), contains('CARREFOUR'));
  });

  test('a second message from the same sender reuses the account', () async {
    final MoneyStore s = await freshStore();
    await s.ingestSms(<SmsMessage>[msg('CIB', 'CIB: Purchase of EGP 486.50 at CARREFOUR on card ending 4821.')]);
    await s.ingestSms(<SmsMessage>[
      msg('CIB', 'CIB: Purchase of EGP 75.00 at UBER on card ending 4821.', at: DateTime(2026, 12, 15, 21, 5)),
    ]);
    expect(s.data.accounts.length, 1);
    expect(s.data.entries.length, 2);
    expect(s.sms.sources.single.written, 2);
  });

  test('the same transaction from two sources is one entry', () async {
    final MoneyStore s = await freshStore();
    final String body = 'CIB: Purchase of EGP 486.50 at CARREFOUR on card ending 4821.';
    final DateTime at = DateTime(2026, 12, 15, 19, 40);
    await s.ingestSms(<SmsMessage>[msg('CIB', body, at: at)]);
    final SmsIngestReport second = await s.ingestSms(<SmsMessage>[msg('CIB', body, at: at)]);
    expect(second.collapsed, 1);
    expect(s.data.entries.length, 1, reason: 'one purchase, one entry');
    expect(s.sms.collapsed.values.single, 2, reason: 'and it says two messages carried it');
  });

  test('a name he corrected is not undone by the next message', () async {
    final MoneyStore s = await freshStore();
    await s.ingestSms(<SmsMessage>[msg('CIB', 'CIB: Purchase of EGP 10.00 at SHOP on card ending 4821.')]);
    final Account made = s.data.accounts.single;
    expect(made.name, 'CIB');

    // He renames it in the Accounts list, which is the same model.
    await s.saveAccount(
      Account(id: made.id, name: 'CIB Visa', kind: made.kind, opening: made.opening, currency: made.currency),
      namedByUser: true,
    );
    expect(s.sms.sources.single.named, isTrue);

    // A later message names the bank in full. His name stands.
    await s.ingestSms(<SmsMessage>[
      msg('CIB', 'Commercial International Bank: purchase of EGP 20.00 at SHOP on card ending 4821.',
          at: DateTime(2026, 12, 15, 22, 0)),
    ]);
    expect(s.data.accounts.single.name, 'CIB Visa');
    expect(s.data.entries.length, 2);
  });

  test('before he names it, a fuller name from a later message is taken', () async {
    final MoneyStore s = await freshStore();
    // A short code that names no bank: the account starts unnamed and the
    // message that names the bank renames it, because he has not touched it.
    await s.ingestSms(<SmsMessage>[msg('9999', 'You spent EGP 30.00 at KIOSK.')]);
    expect(s.data.accounts.single.name, 'Account');
    await s.ingestSms(<SmsMessage>[
      msg('9999', 'Banque Misr: you spent EGP 40.00 at KIOSK.', at: DateTime(2026, 12, 15, 22, 0)),
    ]);
    expect(s.data.accounts.single.name, 'Banque Misr');
    expect(s.data.accounts.length, 1, reason: 'a better name is not a second account');
  });

  test('a message it cannot read is held, writes nothing, and teaching it writes it', () async {
    final MoneyStore s = await freshStore();
    final SmsIngestReport r = await s.ingestSms(<SmsMessage>[
      msg('BDC', 'BDC: transaction of EGP 240.00 ref 8891'),
    ]);
    expect(r.held, 1);
    expect(r.written, 0);
    expect(s.data.entries, isEmpty);
    final HeldSms h = s.sms.held.single;
    expect(h.reason, 'no direction', reason: 'the amount is there, the direction is not');
    expect(h.amount, 240);

    await s.teachHeld(h.id, amount: h.amount, outgoing: true, accountId: s.data.accounts.isEmpty ? '' : s.data.accounts.first.id);
    expect(s.sms.held, isEmpty);
    expect(s.data.entries.single.amount, 240);
    expect(s.data.entries.single.type, 'out');
  });

  test('the direction he taught is used for the next message of the same shape', () async {
    final MoneyStore s = await freshStore();
    await s.ingestSms(<SmsMessage>[msg('BDC', 'BDC: transaction of EGP 240.00 ref 8891')]);
    final HeldSms h = s.sms.held.single;
    // Teaching needs an account; make the one the sender would own.
    await s.ingestSms(<SmsMessage>[msg('BDC', 'BDC: purchase of EGP 10.00 at SHOP', at: DateTime(2026, 12, 15, 20, 0))]);
    await s.teachHeld(h.id, amount: 240, outgoing: true, accountId: s.data.accounts.first.id);

    final SmsIngestReport next = await s.ingestSms(<SmsMessage>[
      msg('BDC', 'BDC: transaction of EGP 90.00 ref 9122', at: DateTime(2026, 12, 15, 23, 0)),
    ]);
    expect(next.written, 1, reason: 'no second question for the same shape');
    expect(next.held, 0);
    final Entry last = s.data.entries.last;
    expect(last.amount, 90);
    expect(last.type, 'out');
  });

  test('a code is dropped and never held or written', () async {
    final MoneyStore s = await freshStore();
    final SmsIngestReport r = await s.ingestSms(<SmsMessage>[
      msg('CIB', 'CIB: your verification code is 483920. Do not share it with anyone.'),
    ]);
    expect(r.total, 0);
    expect(s.sms.held, isEmpty);
    expect(s.data.entries, isEmpty);
    expect(s.sms.sources, isEmpty, reason: 'a code does not make an account');
  });

  test('what it learned survives a restart', () async {
    final MoneyStore s = await freshStore();
    await s.ingestSms(<SmsMessage>[msg('CIB', 'CIB: Purchase of EGP 486.50 at CARREFOUR on card ending 4821.')]);
    await s.persist();

    final MoneyStore again = MoneyStore();
    await again.load();
    expect(again.sms.sources.single.sender, 'cib');
    expect(again.sms.written.length, 1);
  });

  test('a message he never taught drops off the list after 30 days', () async {
    final MoneyStore s = await freshStore();
    final DateTime old = DateTime.now().subtract(const Duration(days: 31));
    await s.ingestSms(<SmsMessage>[msg('BDC', 'BDC: transaction of EGP 240.00 ref 8891', at: old)]);
    expect(s.sms.held.length, 1);
    // The next pass over the phone's messages prunes it.
    await s.ingestSms(<SmsMessage>[msg('CIB', 'CIB: Purchase of EGP 10.00 at SHOP on card ending 4821.')]);
    expect(s.sms.held, isEmpty);
  });
}
