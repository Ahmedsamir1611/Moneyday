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
    expect(ruleShape('BDC: transaction of EGP 240.00 ref 8891'),
        ruleShape('BDC: transaction of EGP 90.00 ref 9122'));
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
    await s.ingestSms(<SmsMessage>[msg('BDC', 'BDC: transaction of EGP 240.00 ref 8891')]);
    expect(s.sms.held.single.reason, 'no direction', reason: 'the amount is there, the direction is not');
    await s.teachHeld(s.sms.held.single.id, amount: 240, outgoing: true, accountId: 'bdc');

    // Take the sender-level answer away, so only the taught rule can write the
    // next one. That is the behaviour being tested.
    s.sms.forSender('bdc')!.learnedOutgoing = null;

    // The rule is on the bank, as a shape.
    expect(s.auto.byId('bdc')!.rules, isNotEmpty);
    expect(s.auto.byId('bdc')!.rules.single.dir, -1);

    final SmsIngestReport next = await s.ingestSms(<SmsMessage>[
      msg('BDC', 'BDC: transaction of EGP 90.00 ref 9122', at: DateTime(2026, 12, 15, 23, 0)),
    ]);
    expect(next.written, 1, reason: 'the taught shape answers for the next one');
    expect(s.data.entries.last.amount, 90);
    expect(s.data.entries.last.type, 'out');
  });
}
