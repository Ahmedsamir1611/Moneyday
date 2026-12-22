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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a shape keeps the words and folds the numbers', () {
    expect(
      ruleShape('BDC: transaction of EGP 240.00 ref 8891'),
      ruleShape('BDC: transaction of EGP 90.00 ref 9122'),
    );
    expect(ruleShape('Purchase at SHOP'), isNot(ruleShape('Purchase at UBER')));
  });

  test('a rule he taught answers the next message of the same shape', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore s = MoneyStore();
    await s.load();
    s.data.accounts.clear();
    s.data.entries.clear();
    s.auto.banks.clear();
    s.data.accounts.add(Account(id: 'bdc', name: 'BDC', kind: 'bank'));
    final AutoBank b = s.auto.ensure('bdc', en: 'BDC');
    b.accountId = 'bdc';

    // The first message cannot be finished: it says nothing about direction.
    await s.ingestSms(<SmsMessage>[
      msg('BDC', 'BDC: transaction of EGP 240.00 ref 8891'),
    ]);
    expect(
      s.sms.held.single.reason,
      'no direction',
      reason: 'the amount is there, the direction is not',
    );
    await s.teachHeld(
      s.sms.held.single.id,
      amount: 240,
      outgoing: true,
      accountId: 'bdc',
    );

    // Take the sender-level answer away, so only the taught rule can write the
    // next one. That is the behaviour being tested.
    s.sms.forSender('bdc')!.learnedOutgoing = null;

    // The rule is on the bank, as a shape.
    expect(s.auto.byId('bdc')!.rules, isNotEmpty);
    expect(s.auto.byId('bdc')!.rules.single.dir, -1);

    final SmsIngestReport next = await s.ingestSms(<SmsMessage>[
      msg(
        'BDC',
        'BDC: transaction of EGP 90.00 ref 9122',
        at: DateTime(2026, 12, 15, 23, 0),
      ),
    ]);
    expect(
      next.written,
      1,
      reason: 'the taught shape answers for the next one',
    );
    expect(s.data.entries.last.amount, 90);
    expect(s.data.entries.last.type, 'out');
  });
  _linkTests();
  _ignoreTests();
}

// ---- Accepting a stranger: one tap writes the sender's waiting messages ----

void _linkTests() {
  test(
    'linking a stranger writes every held message from that sender',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final MoneyStore s = MoneyStore();
      await s.load();
      s.data.accounts.clear();
      s.data.entries.clear();
      s.auto.banks.clear();
      s.data.accounts.add(
        Account(id: 'hsbc', name: 'HSBC', kind: 'bank', currency: 'EGP'),
      );
      final AutoBank b = s.auto.ensure('hsbc', en: 'HSBC');
      b.accountId = 'hsbc';
      s.sms.held.addAll(<HeldSms>[
        HeldSms(
          id: 'h1',
          sender: 'HSBC',
          body: 'Your HSBC Account ******5001 was debited with EGP 100.00',
          at: DateTime(2026, 12, 15, 12, 0),
          reason: 'sender not allowed',
          amount: 100,
          currency: 'EGP',
          merchant: 'HSBC',
        ),
        HeldSms(
          id: 'h2',
          sender: 'HSBC',
          body: 'Your HSBC Account ******5001 was debited with EGP 200.00',
          at: DateTime(2026, 12, 15, 13, 0),
          reason: 'sender not allowed',
          amount: 200,
          currency: 'EGP',
          merchant: 'HSBC',
        ),
        HeldSms(
          id: 'h3',
          sender: 'HSBC',
          body: 'Your HSBC Account ******5001 was credited with EGP 300.00',
          at: DateTime(2026, 12, 15, 14, 0),
          reason: 'sender not allowed',
          amount: 300,
          currency: 'EGP',
          merchant: 'HSBC',
        ),
      ]);

      final int wrote = await s.linkHeld(
        'h1',
        outgoing: true,
        accountId: 'hsbc',
        bankId: 'hsbc',
      );

      expect(wrote, 3);
      expect(
        s.data.entries.length,
        3,
        reason: 'the rest of that sender stops waiting',
      );
      expect(s.sms.held.where((HeldSms h) => h.sender == 'HSBC'), isEmpty);
      expect(
        s.bankFor('hsbc')!.accepts('HSBC'),
        isTrue,
        reason: 'the bank learned the sender',
      );
      expect(s.sms.forSender('HSBC')?.accountId, 'hsbc');
    },
  );
}

void _ignoreTests() {
  test(
    'ignoring a sender drops what it held and skips its later messages',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final MoneyStore s = MoneyStore();
      await s.load();
      s.data.accounts.clear();
      s.data.entries.clear();
      s.auto.banks.clear();
      s.sms.held.clear();
      s.sms.sources.clear();
      s.sms.held.add(
        HeldSms(
          id: 'p1',
          sender: 'Vodafone',
          body: 'مبروك كسبت هدية مجانية كلم',
          at: DateTime(2026, 12, 15, 9, 0),
          reason: 'no amount',
        ),
      );
      expect(await s.ignoreSender('Vodafone'), 1);
      expect(s.sms.held, isEmpty);
      expect(s.sms.forSender('Vodafone')?.ignored, isTrue);

      final SmsIngestReport r = await s.ingestSms(<SmsMessage>[
        msg('Vodafone', 'مبروك كسبت هدية مجانية كلم 1234'),
      ]);
      expect(r.held, 0);
      expect(r.written, 0);
      expect(s.sms.held, isEmpty);
    },
  );
}
