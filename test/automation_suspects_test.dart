/// Four suspicions about the automation's reading path, each as a test:
/// the same message twice, a message for a bank with no linked account,
/// Arabic-Indic digits and a decimal amount, and a burst of messages.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/sms_inbox.dart';
import 'package:moneyday/data/sms_ledger.dart';
import 'package:moneyday/data/sms_parse.dart';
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
  s.data.categories.clear();
  s.data.categories.add(
    Category(id: 'other', en: 'Other', ar: 'تاني', group: 'life'),
  );
  s.data.categories.add(Category(id: 'life', en: 'Life', ar: 'حياة'));
  s.data.accounts.add(
    Account(id: 'a1', name: 'Test Bank', kind: 'bank', keys: <String>['4368']),
  );
  return s;
}

SmsMessage _msg(String body, {String from = 'TESTBANK', int minutesAgo = 0}) =>
    SmsMessage(
      address: from,
      body: body,
      date: DateTime.now().subtract(Duration(minutes: minutesAgo)),
      isOtpOnly: false,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    MoneyStore.pushOverride = null;
  });

  test('the same bank message delivered twice writes one entry', () async {
    final MoneyStore s = await _store();
    s.sms.sources.add(
      SmsSource(sender: 'testbank', accountId: 'a1', name: 'Test Bank'),
    );
    MoneyStore.pushOverride = () async => null;
    final SmsMessage m = _msg('Purchase of EGP 240.00 at SHOP with card 4368');
    final SmsIngestReport first = await s.ingestSms(<SmsMessage>[m]);
    final SmsIngestReport second = await s.ingestSms(<SmsMessage>[m]);
    expect(first.written, 1, reason: 'the first read records it');
    expect(second.written, 0, reason: 'the second read is the same message');
    expect(s.data.entries.length, 1, reason: 'one message is one row');
  });

  test('a message for a bank with no account linked waits for him', () async {
    final MoneyStore s = await _store();
    // The sender is known but has no account.
    s.sms.sources.add(
      SmsSource(sender: 'testbank', accountId: '', name: 'Test Bank'),
    );
    MoneyStore.pushOverride = () async => null;
    final SmsIngestReport r = await s.ingestSms(<SmsMessage>[
      _msg('Purchase of EGP 90.00 at CAFE with card 4368'),
    ]);
    // The sender is known but points at no account, so there is no account to
    // file it into: it waits in the queue and he picks. It is never written
    // into an account nobody chose.
    expect(r.written, 0);
    expect(r.held, 1);
    expect(s.data.entries, isEmpty);
    expect(s.sms.held.single.reason, 'no account');
    expect(s.sms.held.single.body, contains('CAFE'));
  });

  test('Arabic-Indic digits and a decimal amount are read as a number', () {
    final SmsReading r = parseSms(
      'TESTBANK',
      'تم خصم ١٢٣٫٤٥ جنيه من كارت ٤٣٦٨',
    );
    expect(r.amount, closeTo(123.45, 0.001));
    expect(r.last4, '4368');
  });

  test(
    'a burst of messages is one read with every message accounted for',
    () async {
      final MoneyStore s = await _store();
      s.sms.sources.add(
        SmsSource(sender: 'testbank', accountId: 'a1', name: 'Test Bank'),
      );
      MoneyStore.pushOverride = () async => null;
      final List<SmsMessage> burst = <SmsMessage>[
        for (int i = 1; i <= 10; i++)
          _msg(
            'Purchase of EGP ${i * 10}.00 at SHOP$i with card 4368',
            minutesAgo: 10 - i,
          ),
      ];
      final SmsIngestReport r = await s.ingestSms(burst);
      expect(r.written, 10, reason: 'ten messages, ten rows');
      expect(s.data.entries.length, 10);
      expect(
        r.written + r.held + r.collapsed,
        10,
        reason: 'every message is accounted for exactly once',
      );
    },
  );
}
