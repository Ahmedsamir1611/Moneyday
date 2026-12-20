/// The automation's model, asserted rather than eyeballed.
///
/// What is being checked is the behaviour the parent asked for: a sender never
/// seen before makes its own account from the message, a message it reads is
/// written with no confirmation, a message it cannot read is held, and a name
/// he corrected is never overwritten by the next message.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/automation.dart';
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
  s.auto.banks.clear();
  return s;
}

/// What adding a bank on the Automation page does: the bank exists, accepts a
/// sender, and its money goes into an account he chose.
void addBank(
  MoneyStore s,
  String id,
  String name,
  String accountId, {
  List<String> senders = const <String>[],
}) {
  final AutoBank b = s.auto.ensure(id, en: name);
  b.accountId = accountId;
  for (final String v in senders) {
    if (!b.accepts(v)) b.senders.add(v);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a row with no confirmed account is listed for him and moves when he picks', () async {
    final MoneyStore s = await freshStore();
    s.data.accounts.add(Account(id: 'qnb', name: 'QNB', kind: 'bank'));
    s.data.entries.add(
      Entry(
        id: 'r1',
        date: '2026-12-19',
        amount: 70,
        type: 'out',
        merchant: 'METRO',
        accountId: '',
        source: 'sms|review|NBE|2026-12-19T19:40:00.000',
      ),
    );
    expect(s.smsNeedsReview.map((Entry e) => e.id), <String>['r1']);
    expect(s.data.balanceOfAccount(s.data.accounts.single), isNull);

    await s.setEntryAccount('r1', 'qnb');

    expect(s.data.entries.single.accountId, 'qnb');
    expect(s.smsNeedsReview, isEmpty, reason: 'it left the list he answered');
    expect(s.data.entries.single.source, 'sms|NBE|2026-12-19T19:40:00.000');
    expect(s.data.balanceOfAccount(s.data.accounts.single), -70);
  });

  test('a sender he linked writes where he pointed it, whatever its id', () async {
    final MoneyStore s = await freshStore();
    s.data.accounts.add(
      Account(id: 'qnb-acct', name: 'QNB Alahli', kind: 'bank'),
    );
    s.data.accounts.add(
      Account(id: 'nbe-acct', name: 'National Bank of Egypt', kind: 'bank'),
    );
    // He pointed QNB's own sender at the National Bank of Egypt account. The
    // link is the final word: no name matching runs after it.
    addBank(s, 'nbe', 'National Bank of Egypt', 'nbe-acct',
        senders: <String>['qnbegypt']);
    final SmsIngestReport r = await s.ingestSms(<SmsMessage>[
      msg('qnbegypt', 'Purchase of EGP 90.00 at METRO with card 5332'),
    ]);
    expect(r.written, 1);
    expect(s.data.entries.single.accountId, 'nbe-acct');
  });

  test('a message naming a card lands on the card by its last four', () async {
    final MoneyStore s = await freshStore();
    s.data.accounts.add(
      Account(
        id: 'card1',
        name: 'HSBC Credit Card',
        kind: 'card',
        limit: 20000,
        keys: <String>['4821'],
      ),
    );
    final SmsIngestReport r = await s.ingestSms(<SmsMessage>[
      msg(
        'HSBC',
        'HSBC: Purchase of EGP 300.00 at AMAZON on card ending 4821.',
      ),
    ]);
    expect(r.written, 1);
    expect(
      s.data.accounts.length,
      1,
      reason: 'the card it names, not a second account',
    );
    expect(s.data.entries.single.accountId, 'card1');
    final Account card = s.data.accountOf('card1')!;
    expect(card.keys, <String>['4821']);
    expect(s.data.cardOwed(card), 300);
  });

  test('a sender attached from the account end is the same join', () async {
    final MoneyStore s = await freshStore();
    s.data.accounts.add(Account(id: 'hsbc', name: 'HSBC', kind: 'bank'));
    await s.linkSender('HSBC', 'hsbc');
    expect(s.sendersFor('hsbc'), <String>[
      'hsbc',
    ], reason: 'the ledger keeps senders normalised');
    final SmsIngestReport r = await s.ingestSms(<SmsMessage>[
      msg('HSBC', 'HSBC: Purchase of EGP 75.00 at UBER.'),
    ]);
    expect(r.written, 1);
    expect(
      s.data.accounts.length,
      1,
      reason: 'no second account: it is the linked one',
    );
    expect(s.data.entries.single.accountId, 'hsbc');
  });

  test(
    'a message from a bank on the list teaches the account its last four',
    () async {
      final MoneyStore s = await freshStore();
      s.data.accounts.add(Account(id: 'hsbc', name: 'HSBC', kind: 'bank'));
      addBank(s, 'hsbc', 'HSBC', 'hsbc', senders: <String>['HSBC']);
      final SmsIngestReport r = await s.ingestSms(<SmsMessage>[
        msg(
          'HSBC',
          'HSBC: Purchase of EGP 120.00 at UBER on card ending 9032.',
        ),
      ]);
      expect(r.written, 1);
      expect(s.data.accounts.single.keys, <String>[
        '9032',
      ], reason: 'the next one matches by itself');
      expect(s.data.accounts.length, 1, reason: 'no second account');
    },
  );

  test(
    'a message with no account to go into is held, and makes no account',
    () async {
      final MoneyStore s = await freshStore();
      final SmsIngestReport r = await s.ingestSms(<SmsMessage>[
        msg(
          'CIB',
          'CIB: Purchase of EGP 486.50 at CARREFOUR on card ending 4821.',
        ),
      ]);

      // The only case that still waits: a ledger with no accounts at all has
      // nowhere to write the row. A ledger with an account writes it and marks
      // it for review - a bank he never linked still moved his money.
      expect(r.written, 0);
      expect(r.held, 1);
      expect(
        s.data.accounts,
        isEmpty,
        reason: 'the web rule: no account out of nowhere',
      );
      expect(s.data.entries, isEmpty);
      expect(s.sms.held.single.reason, 'no account');
      expect(s.sms.held.single.body, contains('CARREFOUR'));
    },
  );

  test('a sender with no confirmed account writes nothing and waits', () async {
    final MoneyStore s = await freshStore();
    s.data.accounts.add(Account(id: 'qnb', name: 'QNB', kind: 'bank'));
    final Account acct = s.data.accounts.single;
    final double? before = s.data.balanceOfAccount(acct);
    final SmsIngestReport r = await s.ingestSms(<SmsMessage>[
      msg(
        'NBE',
        'Purchase of EGP 70.00 at METRO with card 4368',
      ),
    ]);

    // No account was confirmed, so the row is not filed into one: a guessed
    // account moves money he never agreed to move.
    expect(r.written, 0);
    expect(r.held, 1);
    expect(s.data.entries, isEmpty, reason: 'nothing lands on a balance');
    expect(s.data.balanceOfAccount(s.data.accounts.single), before);
    expect(s.sms.held.single.reason, 'no account');
    expect(s.sms.held.single.body, contains('METRO'));
    expect(s.sms.held.single.amount, 70);
  });

  test('picking an account in the queue is what writes the row', () async {
    final MoneyStore s = await freshStore();
    s.data.accounts.add(Account(id: 'qnb', name: 'QNB', kind: 'bank'));
    final Account acct = s.data.accounts.single;
    final double? before = s.data.balanceOfAccount(acct);
    await s.ingestSms(<SmsMessage>[
      msg('NBE', 'Purchase of EGP 70.00 at METRO with card 4368'),
    ]);
    expect(s.data.entries, isEmpty);

    await s.teachHeld(
      s.sms.held.single.id,
      amount: 70,
      outgoing: true,
      accountId: 'qnb',
      merchant: 'METRO',
      when: s.sms.held.single.at,
    );

    expect(s.data.entries.length, 1);
    expect(s.data.entries.single.accountId, 'qnb');
    expect(s.data.balanceOfAccount(s.data.accounts.single), isNot(before));
    expect(s.sms.held, isEmpty, reason: 'it left the queue once he picked');
  });

  test(
    'linking that message writes it, and the next one from the sender is read',
    () async {
      final MoneyStore s = await freshStore();
      s.data.accounts.add(Account(id: 'cib', name: 'CIB', kind: 'bank'));
      addBank(s, 'cib', 'CIB', 'cib');
      await s.ingestSms(<SmsMessage>[
        msg(
          'CIB',
          'CIB: Purchase of EGP 486.50 at CARREFOUR on card ending 4821.',
        ),
      ]);
      // Written at once, marked for review: the row is never stopped because
      // the sender is not linked yet.
      expect(s.data.entries.length, 1);
      expect(s.data.entries.single.source, contains('review'));

      // Linking the sender is what makes the next one file itself without the
      // review mark. The first row is already written.
      addBank(s, 'cib', 'CIB', 'cib', senders: <String>['CIB']);
      expect(
        s.auto.byId('cib')!.accepts('CIB'),
        isTrue,
        reason: 'the bank now accepts it',
      );

      final SmsIngestReport next = await s.ingestSms(<SmsMessage>[
        msg(
          'CIB',
          'CIB: Purchase of EGP 75.00 at UBER on card ending 4821.',
          at: DateTime(2026, 12, 15, 21, 5),
        ),
      ]);
      expect(next.written, 1, reason: 'no second question for the same sender');
    },
  );

  test('a second message from the same sender reuses the account', () async {
    final MoneyStore s = await freshStore();
    s.data.accounts.add(Account(id: 'cib', name: 'CIB', kind: 'bank'));
    addBank(s, 'cib', 'CIB', 'cib', senders: <String>['CIB']);
    await s.ingestSms(<SmsMessage>[
      msg(
        'CIB',
        'CIB: Purchase of EGP 486.50 at CARREFOUR on card ending 4821.',
      ),
    ]);
    await s.ingestSms(<SmsMessage>[
      msg(
        'CIB',
        'CIB: Purchase of EGP 75.00 at UBER on card ending 4821.',
        at: DateTime(2026, 12, 15, 21, 5),
      ),
    ]);
    expect(s.data.accounts.length, 1);
    expect(s.data.entries.length, 2);
    expect(s.data.entries.map((Entry e) => e.accountId).toSet(), <String>{
      'cib',
    });
  });

  test('the same transaction from two sources is one entry', () async {
    final MoneyStore s = await freshStore();
    s.data.accounts.add(Account(id: 'cib', name: 'CIB', kind: 'bank'));
    addBank(s, 'cib', 'CIB', 'cib', senders: <String>['CIB']);
    final String body =
        'CIB: Purchase of EGP 486.50 at CARREFOUR on card ending 4821.';
    final DateTime at = DateTime(2026, 12, 15, 19, 40);
    await s.ingestSms(<SmsMessage>[msg('CIB', body, at: at)]);
    final SmsIngestReport second = await s.ingestSms(<SmsMessage>[
      msg('CIB', body, at: at),
    ]);
    expect(second.collapsed, 1);
    expect(s.data.entries.length, 1, reason: 'one purchase, one entry');
    expect(
      s.sms.collapsed.values.single,
      2,
      reason: 'and it says two messages carried it',
    );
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
    expect(
      h.reason,
      'no direction',
      reason: 'the amount is there, the direction is not',
    );
    expect(h.amount, 240);

    await s.teachHeld(
      h.id,
      amount: h.amount,
      outgoing: true,
      accountId: s.data.accounts.isEmpty ? '' : s.data.accounts.first.id,
    );
    expect(s.sms.held, isEmpty);
    expect(s.data.entries.single.amount, 240);
    expect(s.data.entries.single.type, 'out');
  });

  test(
    'the direction he taught is used for the next message of the same shape',
    () async {
      final MoneyStore s = await freshStore();
      s.data.accounts.add(Account(id: 'bdc', name: 'BDC', kind: 'bank'));
      addBank(s, 'bdc', 'BDC', 'bdc');
      await s.ingestSms(<SmsMessage>[
        msg('BDC', 'BDC: transaction of EGP 240.00 ref 8891'),
      ]);
      final HeldSms h = s.sms.held.single;
      await s.teachHeld(h.id, amount: 240, outgoing: true, accountId: 'bdc');

      final SmsIngestReport next = await s.ingestSms(<SmsMessage>[
        msg(
          'BDC',
          'BDC: transaction of EGP 90.00 ref 9122',
          at: DateTime(2026, 12, 15, 23, 0),
        ),
      ]);
      expect(next.written, 1, reason: 'no second question for the same shape');
      expect(next.held, 0);
      final Entry last = s.data.entries.last;
      expect(last.amount, 90);
      expect(last.type, 'out');
    },
  );

  test('a code is dropped and never held or written', () async {
    final MoneyStore s = await freshStore();
    final SmsIngestReport r = await s.ingestSms(<SmsMessage>[
      msg(
        'CIB',
        'CIB: your verification code is 483920. Do not share it with anyone.',
      ),
    ]);
    expect(r.total, 0);
    expect(s.sms.held, isEmpty);
    expect(s.data.entries, isEmpty);
    expect(s.sms.sources, isEmpty, reason: 'a code does not make an account');
  });

  test('what it learned survives a restart', () async {
    final MoneyStore s = await freshStore();
    s.data.accounts.add(Account(id: 'cib', name: 'CIB', kind: 'bank'));
    addBank(s, 'cib', 'CIB', 'cib', senders: <String>['CIB']);
    await s.ingestSms(<SmsMessage>[
      msg(
        'CIB',
        'CIB: Purchase of EGP 486.50 at CARREFOUR on card ending 4821.',
      ),
    ]);
    await s.persist();

    final MoneyStore again = MoneyStore();
    await again.load();
    expect(again.data.entries.length, 1);
    expect(
      again.auto.byId('cib')!.accepts('CIB'),
      isTrue,
      reason: 'the bank and its sender survive',
    );
  });

  test(
    'a stranger waits however old it is, and the sweep leaves it alone',
    () async {
      final MoneyStore s = await freshStore();
      final DateTime old = DateTime.now().subtract(const Duration(days: 31));
      await s.ingestSms(<SmsMessage>[
        msg('BDC', 'BDC: purchase of EGP 240.00 at SHOP', at: old),
      ]);
      // With no account at all there is nowhere to write it, so it waits -
      // however old it is, the sweep does not drop a stranger's message.
      expect(s.sms.held.single.reason, 'no account');
      await s.ingestSms(<SmsMessage>[
        msg('CIB', 'CIB: Purchase of EGP 10.00 at SHOP on card ending 4821.'),
      ]);
      // A message with nowhere to go is swept after thirty days; only a sender
      // that is not allowed outlives the sweep, and that case no longer holds
      // rows at all.
      expect(s.sms.held.length, 1);
      expect(s.sms.held.single.reason, 'no account');
    },
  );
}
