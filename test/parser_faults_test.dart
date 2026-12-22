/// The parser faults a hostile tester found: a direction decided by the wrong
/// word, an Arabic merchant lost, and a message that is not its own identity.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/format.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/reminders.dart';
import 'package:moneyday/data/sms_inbox.dart';
import 'package:moneyday/data/sms_parse.dart';
import 'package:moneyday/data/sms_ledger.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kSession: 'account',
    MoneyStore.kToken: 'token-for-tests',
  });
  final MoneyStore s = MoneyStore();
  await s.load();
  s.data.accounts.clear();
  s.data.entries.clear();
  s.data.accounts.add(
    Account(id: 'a1', name: 'Test Bank', kind: 'bank', keys: <String>['4368']),
  );
  s.sms.sources.add(
    SmsSource(sender: 'testbank', accountId: 'a1', name: 'Test Bank'),
  );
  MoneyStore.pushOverride = () async => null;
  return s;
}

SmsMessage _m(String body, {DateTime? at, String from = 'TESTBANK'}) =>
    SmsMessage(
      address: from,
      body: body,
      date: at ?? DateTime.now(),
      isOtpOnly: false,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => MoneyStore.pushOverride = null);

  test('an incoming payment is incoming whichever word comes first', () {
    final SmsReading a = parseSms(
      'TESTBANK',
      'Payment received: EGP 500.00 from SALMA',
    );
    expect(a.outgoing, isFalse, reason: 'money from a person is money in');
    final SmsReading b = parseSms(
      'TESTBANK',
      'Received EGP 500.00 from SALMA as a payment',
    );
    expect(b.outgoing, isFalse);
    final SmsReading c = parseSms('TESTBANK', 'Payment to SALMA of EGP 500.00');
    expect(c.outgoing, isTrue, reason: 'money to a person is money out');
    final SmsReading d = parseSms('TESTBANK', 'Purchase of EGP 500.00 at SHOP');
    expect(d.outgoing, isTrue);
  });

  test('an Arabic merchant is read, not dropped', () {
    final SmsReading r = parseSms(
      'TESTBANK',
      'تم خصم مبلغ 240.00 جنيه لدى طلبات من كارت 4368',
    );
    expect(r.merchant.toLowerCase(), contains('طلبات'));
    expect(r.outgoing, isTrue);
  });

  test('two different purchases on the same day stay two entries', () async {
    final MoneyStore s = await _store();
    final DateTime at = DateTime(2026, 12, 10, 9);
    final SmsIngestReport r = await s.ingestSms(<SmsMessage>[
      _m(
        'Purchase of EGP 60.00 at SHOP ONE with card 4368 on 10/12/2026',
        at: at,
      ),
      _m(
        'Purchase of EGP 60.00 at SHOP TWO with card 4368 on 10/12/2026',
        at: at,
      ),
    ]);
    expect(r.written, 2, reason: 'two purchases, two rows');
    expect(s.data.entries.length, 2);
  });

  test(
    'the same message delivered twice is one entry, with or without a date',
    () async {
      final MoneyStore s = await _store();
      final DateTime at = DateTime(2026, 12, 10, 9);
      const String body = 'Purchase of EGP 60.00 at SHOP ONE with card 4368';
      final SmsIngestReport first = await s.ingestSms(<SmsMessage>[
        _m(body, at: at),
      ]);
      final SmsIngestReport second = await s.ingestSms(<SmsMessage>[
        _m(body, at: at.add(const Duration(minutes: 1))),
      ]);
      expect(first.written, 1);
      expect(second.written, 0, reason: 'the same words are the same message');
      expect(s.data.entries.length, 1);
    },
  );

  test('one number prints the same way in a notice as on a screen', () {
    // A whole pound and a half-piastre both read the way formatMoney prints
    // them, in the notice as on the screen.
    expect(Reminders.money(900), formatMoney(900));
    expect(Reminders.money(2.675), formatMoney(2.675));
    expect(formatMoney(2.675), '2.68');
    expect(formatMoney(900), '900');
  });
}
