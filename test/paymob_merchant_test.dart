/// A card purchase names its shop after the processor's prefix.
///
/// His message: "From HSBC: 22DEC26 PAYMOBS*AGORA Ven Purchase from
/// 014-328***-001 EGP 100.00- Your available balance is EGP 16,823.74". The row
/// was right about the money and empty about the shop, so it was titled
/// "Other".

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/remote.dart';
import 'package:moneyday/data/sms_inbox.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync_engine.dart';
import 'package:moneyday/data/taxonomy.dart';
import 'package:moneyday/data/sms_parse.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _paymob =
    'From HSBC: 22DEC26 PAYMOBS*AGORA Ven Purchase from 014-328***-001 EGP '
    '100.00- Your available balance is EGP 16,823.74';

class _Server implements Remote {
  @override
  Future<List<Row>> selectSince(String table, String sinceIso,
          {int limit = 500, String? sinceId}) async => <Row>[];
  @override
  Future<Row?> selectOne(String table, Row match) async => null;
  @override
  Future<Row?> insert(String table, Row row) async => row;
  @override
  Future<Row?> update(String table, Row match, Row patch, int rev) async => null;
  @override
  Future<Row?> upsert(String table, Row row, String onConflict) async => row;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a named shop lands in Shopping, not in Other', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      MoneyStore.kSession: 'account',
      MoneyStore.kToken: 'token',
      MoneyStore.kEmail: 'ahmed@example.com',
    });
    final MoneyStore s = MoneyStore();
    await s.load();
    MoneyStore.pushOverride = () async => null;
    MoneyStore.refreshOverride = () async => null;
    s.engineFactory = (Ledger l) => SyncEngine(ledger: l, remote: _Server());
    s.data.accounts = <Account>[
      Account(id: 'a1', name: 'HSBC', kind: 'bank', currency: 'EGP'),
    ];
    // His own tree, as the app seeds it.
    s.data.categories = <Category>[
      for (final CatSeed c in kCategoryTree)
        Category(id: c.id, en: c.en, ar: c.ar, group: c.parent, icon: c.icon),
    ];
    final bank = s.auto.ensure('hsbc', en: 'HSBC');
    bank.accountId = 'a1';
    bank.sms = true;
    bank.senders.add('HSBC');
    s.sms.armedAt = DateTime(2026, 12, 1);
    await s.ingestSms(<SmsMessage>[
      SmsMessage(
        address: 'HSBC',
        body: _paymob,
        date: DateTime(2026, 12, 22, 14, 18),
        isOtpOnly: false,
      ),
    ], fromInbox: true);
    final Entry row = s.data.entries.first;
    expect(row.merchant, 'AGORA');
    expect(
      s.data.categoryOf(row.categoryId)?.en,
      'Shopping',
      reason: 'a named shop with no match is shopping, not "Other"',
    );
    MoneyStore.pushOverride = null;
    MoneyStore.refreshOverride = null;
  });

  test('the shop after the processor prefix is the merchant', () {
    final SmsReading r = parseSms(
      'HSBC',
      _paymob,
      now: DateTime(2026, 12, 22, 14, 18),
    );
    expect(r.ok, isTrue);
    expect(r.outgoing, isTrue);
    expect(r.amount, 100);
    expect(
      r.merchant,
      'AGORA',
      reason: 'the name follows PAYMOBS* and the description follows the name',
    );
  });

  test('the same shape from another processor reads the same way', () {
    final SmsReading r = parseSms(
      'CIB',
      'CIB: Purchase of EGP 250.00 at SPINNEYS on 14/12/2026.',
      now: DateTime(2026, 12, 14, 12),
    );
    expect(r.merchant, 'SPINNEYS');
  });
}
