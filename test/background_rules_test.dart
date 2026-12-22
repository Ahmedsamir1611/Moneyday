/// A background read with no rules holds every message.
///
/// The automation's banks, linked senders and settings live on the account,
/// not on the phone: in database mode nothing of the rules is written locally.
/// The background entrypoint used to run `load()` and then drain, so it read
/// every message with no bank and no sender linked - found no account for the
/// message, held it as "needs you", and the row was written only when the app
/// opened and pulled the profile. That is the sequence he photographed.

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/remote.dart';
import 'package:moneyday/data/sms_inbox.dart';
import 'package:moneyday/data/sms_ledger.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _paymob =
    'From HSBC: 22DEC26 PAYMOBS*AGORA Ven Purchase from 014-328***-001 EGP '
    '100.00- Your available balance is EGP 16,823.74';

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

Future<MoneyStore> _store(_Server server) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kSession: 'account',
    MoneyStore.kToken: 'token',
    MoneyStore.kEmail: 'ahmed@example.com',
  });
  final MoneyStore s = MoneyStore();
  await s.load();
  MoneyStore.pushOverride = () async => null;
  MoneyStore.refreshOverride = () async => null;
  s.engineFactory = (Ledger l) => SyncEngine(ledger: l, remote: server);
  return s;
}

SmsMessage _msg() => SmsMessage(
  address: 'HSBC',
  body: _paymob,
  date: DateTime(2026, 12, 22, 14, 18),
  isOtpOnly: false,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() {
    MoneyStore.pushOverride = null;
    MoneyStore.refreshOverride = null;
    MoneyStore.readProfileOverride = null;
  });

  test('with no rules a message has no account and is held', () async {
    final MoneyStore s = await _store(_Server());
    // A fresh store is exactly what the background entrypoint had before it
    // pulled the profile: an account, no banks, no linked senders.
    expect(s.auto.banks, isEmpty);
    await s.ingestSms(<SmsMessage>[_msg()], fromInbox: true);
    expect(
      s.data.entries,
      isEmpty,
      reason: 'no rules means no account to file it on',
    );
    expect(s.sms.held.length, 1, reason: 'it waits as "needs you"');
    expect(s.sms.held.first.reason, 'no account');
  });

  test('the rules from the profile make the same message land', () async {
    final MoneyStore s = await _store(_Server());
    // The profile row as the account holds it: the bank, its account and the
    // sender that writes into it.
    MoneyStore.readProfileOverride = () async => <String, dynamic>{
      'id': 'u1',
      'display_name': 'Ahmed',
      'lang': 'en',
      'automation_config': <String, dynamic>{
        'auto': <String, dynamic>{
          'banks': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'hsbc',
              'en': 'HSBC',
              'ar': 'HSBC',
              'senders': <String>['HSBC'],
              'sms': true,
              'acct': 'a1',
            },
          ],
        },
        'sms': <String, dynamic>{},
      },
    };
    await s.pullProfile();
    s.data.accounts = <Account>[
      Account(id: 'a1', name: 'HSBC', kind: 'bank', currency: 'EGP'),
    ];
    s.sms.armedAt = DateTime(2026, 12, 1);
    await s.ingestSms(<SmsMessage>[_msg()], fromInbox: true);
    expect(s.sms.held, isEmpty, reason: 'the rules found it an account');
    expect(s.data.entries.length, 1);
    expect(s.data.entries.first.accountId, 'a1');
    expect(s.data.entries.first.merchant, 'AGORA');
  });
}
