/// A QNB IPN transfer with a source account and no beneficiary is spending.
///
/// His message, verbatim: "IPN transfer sent with amount of EGP 3.00 from 1153
/// on 22/12 at 12:40 PM. Ref# 9d751601. For more details call 19700." His
/// phone said "Needs you" for it. There is nothing to ask: money left the
/// account, so it is an expense, and the app has to record it by itself.

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/automation.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/remote.dart';
import 'package:moneyday/data/sms_inbox.dart';
import 'package:moneyday/data/sms_ledger.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// His own message, verbatim.
const String _qnbIpn =
    'IPN transfer sent with amount of EGP 3.00 from 1153 on 22/12 at 12:40 PM. '
    'Ref# 9d751601. For more details call 19700.';

class _Server implements Remote {
  final Map<String, Map<String, Row>> tables = <String, Map<String, Row>>{};

  @override
  Future<List<Row>> selectSince(String table, String sinceIso,
          {int limit = 500, String? sinceId}) async =>
      <Row>[for (final Row r in (tables[table] ?? <String, Row>{}).values) r];

  @override
  Future<Row?> selectOne(String table, Row match) async => null;

  @override
  Future<Row?> insert(String table, Row row) async {
    final Row stored = <String, dynamic>{...row, 'rev': 1};
    (tables[table] ??= <String, Row>{})[rowKey(table, row)] = stored;
    return stored;
  }

  @override
  Future<Row?> update(String table, Row match, Row patch, int rev) async => null;

  @override
  Future<Row?> upsert(String table, Row row, String onConflict) async =>
      insert(table, row);
}

Future<MoneyStore> _signedIn(_Server server) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kSession: 'account',
    MoneyStore.kToken: 'token',
    MoneyStore.kEmail: 'ahmed@example.com',
  });
  final MoneyStore s = MoneyStore();
  await s.load();
  MoneyStore.pushOverride = () async => null;
  MoneyStore.refreshOverride = () async => null;
  MoneyStore.readProfileOverride = () async => <String, dynamic>{
    'id': 'u1',
    'display_name': 'Ahmed',
  };
  s.engineFactory = (Ledger l) => SyncEngine(ledger: l, remote: server);
  await s.connectAccount();
  return s;
}

/// The QNB account, and the bank pointed at it, exactly as his page shows it:
/// the sender is "QNB EGYPT" and the bank was saved as "QNB".
Future<void> _qnb(MoneyStore s) async {
  await s.saveAccount(
    Account(
      id: 'q1',
      name: 'QNB',
      currency: 'EGP',
      kind: 'bank',
      keys: const <String>['1153'],
    ),
  );
  final AutoBank bank = s.auto.ensure('qnb', en: 'QNB');
  bank.accountId = 'q1';
  bank.sms = true;
  bank.senders.add('QNB');
  s.sms.armedAt = DateTime(2026, 12, 1);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    MoneyStore.pushOverride = null;
    MoneyStore.refreshOverride = null;
    MoneyStore.readProfileOverride = null;
    MoneyStore.instapayFeeRate = 0.001;
  });

  test('an IPN from his account with no beneficiary is an expense', () async {
    final MoneyStore s = await _signedIn(_Server());
    await _qnb(s);
    final SmsIngestReport report = await s.ingestSms(<SmsMessage>[
      SmsMessage(
        address: 'QNB EGYPT',
        body: _qnbIpn,
        date: DateTime(2026, 12, 22, 12, 40),
        isOtpOnly: false,
      ),
    ], fromInbox: true);

    expect(report.written, 1, reason: 'it is recorded, not asked about');
    expect(report.held, 0, reason: 'nothing about it needs him');
    expect(s.sms.held, isEmpty, reason: 'the needs-you queue stays empty');
    expect(s.smsNeedsReview, isEmpty, reason: 'no row needs an account');

    final Entry row = s.data.entries.first;
    expect(row.type, 'out', reason: 'money left the account');
    expect(row.amount, 3);
    expect(row.accountId, 'q1', reason: 'filed on the account it came out of');
    expect(
      row.toAccountId,
      isEmpty,
      reason: 'no other end of his, so it is spending, not a transfer',
    );
  });

  test('the sender named in full is the bank saved short', () async {
    final MoneyStore s = await _signedIn(_Server());
    await _qnb(s);
    expect(
      s.auto.forSender('QNB EGYPT')?.id,
      'qnb',
      reason: 'the phone writes the sender in full, the bank was saved short',
    );
  });
}
