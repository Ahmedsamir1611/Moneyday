/// Two rows are one purchase when the day, amount, direction and account match
/// and the merchants are compatible: equal, or one of them empty.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/sms_inbox.dart';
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

SmsMessage _m(String body, DateTime at) =>
    SmsMessage(address: 'TESTBANK', body: body, date: at, isOtpOnly: false);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => MoneyStore.pushOverride = null);

  test('a row typed by hand meets the bank message naming the shop', () async {
    final MoneyStore s = await _store();
    s.data.entries.add(
      Entry(
        id: '9001',
        date: '2026-12-10',
        amount: 300,
        type: 'out',
        accountId: 'a1',
        merchant: '',
        month: '2026-12',
      ),
    );
    final SmsIngestReport r = await s.ingestSms(<SmsMessage>[
      _m(
        'Purchase of EGP 300.00 at AMAZON with card 4368 on 10/12/2026',
        DateTime(2026, 12, 10, 12),
      ),
    ]);
    expect(r.written, 0, reason: 'one purchase, not two');
    expect(s.data.entries.length, 1);
    expect(
      s.data.entries.single.merchant,
      'AMAZON',
      reason: 'the row takes the name the message carries',
    );
  });

  test('the bank message first, then the row typed by hand', () async {
    final MoneyStore s = await _store();
    final SmsIngestReport first = await s.ingestSms(<SmsMessage>[
      _m(
        'Purchase of EGP 300.00 at AMAZON with card 4368 on 10/12/2026',
        DateTime(2026, 12, 10, 12),
      ),
    ]);
    expect(first.written, 1);
    // He types the same purchase himself, with no merchant.
    s.data.entries.add(
      Entry(
        id: '9002',
        date: '2026-12-10',
        amount: 300,
        type: 'out',
        accountId: 'a1',
        merchant: '',
        month: '2026-12',
      ),
    );
    final SmsIngestReport again = await s.ingestSms(<SmsMessage>[
      _m(
        'Purchase of EGP 300.00 at AMAZON with card 4368 on 10/12/2026',
        DateTime(2026, 12, 10, 12),
      ),
    ]);
    expect(again.written, 0, reason: 'the message is already recorded');
    expect(
      s.data.entries.length,
      2,
      reason: 'his typed row is not removed behind his back',
    );
  });

  test('two bank messages at different shops are two purchases', () async {
    final MoneyStore s = await _store();
    final SmsIngestReport r = await s.ingestSms(<SmsMessage>[
      _m(
        'Purchase of EGP 60.00 at SHOP ONE with card 4368 on 10/12/2026',
        DateTime(2026, 12, 10, 9),
      ),
      _m(
        'Purchase of EGP 60.00 at SHOP TWO with card 4368 on 10/12/2026',
        DateTime(2026, 12, 10, 9),
      ),
    ]);
    expect(r.written, 2);
    expect(s.data.entries.length, 2);
  });
}
