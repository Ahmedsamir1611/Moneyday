/// What the automation writes has to be in the ledger, and stay there.
///
/// Three ways it went missing, all of them photographed on his phone:
/// a message read while the app was closed was written by an engine with no
/// connection to the account and its queue was emptied anyway; a row the
/// account refused was deleted from the list while the dialog said it was
/// added; and an InstaPay transfer written by HSBC as "IPN outward transfer"
/// got no fee, because the recogniser wanted the two words side by side.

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
const String _hsbcDebit =
    'Your HSBC Account ****5001 was debited with IPN outward transfer for EGP '
    '4,004.00 on 22-12-2026 09:07 to 0155 with reference a169aeef. For further '
    'details, please contact HSBC call centre';

class _Server implements Remote {
  _Server({this.refuseEntries = false});

  final bool refuseEntries;
  final Map<String, Map<String, Row>> tables = <String, Map<String, Row>>{};

  @override
  Future<List<Row>> selectSince(String table, String sinceIso,
          {int limit = 500, String? sinceId}) async =>
      <Row>[for (final Row r in (tables[table] ?? <String, Row>{}).values) r];

  @override
  Future<Row?> selectOne(String table, Row match) async => null;

  @override
  Future<Row?> insert(String table, Row row) async {
    if (refuseEntries && table == 'entries') {
      throw RemoteRejected('23514', 'violates check constraint "entries_kind"');
    }
    final Row stored = <String, dynamic>{...row, 'rev': 1};
    (tables[table] ??= <String, Row>{})[rowKey(table, row)] = stored;
    return stored;
  }

  @override
  Future<Row?> update(String table, Row match, Row patch, int rev) async => null;

  @override
  Future<Row?> upsert(String table, Row row, String onConflict) async {
    if (refuseEntries && table == 'entries') {
      throw RemoteRejected('23514', 'violates check constraint "entries_kind"');
    }
    return insert(table, row);
  }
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

Future<void> _hsbc(MoneyStore s, {bool fee = true}) async {
  await s.saveAccount(
    Account(
      id: 'a1',
      name: 'HSBC',
      currency: 'EGP',
      kind: 'bank',
      addInstapayFee: fee,
    ),
  );
  final AutoBank bank = s.auto.ensure('hsbc', en: 'HSBC');
  bank.accountId = 'a1';
  bank.sms = true;
  bank.senders.add('HSBC');
  s.sms.armedAt = DateTime(2026, 12, 1);
}

Future<SmsIngestReport> _ingest(MoneyStore s) => s.ingestSms(<SmsMessage>[
  SmsMessage(
    address: 'HSBC',
    body: _hsbcDebit,
    date: DateTime(2026, 12, 22, 9, 7),
    isOtpOnly: false,
  ),
], fromInbox: true);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    MoneyStore.pushOverride = null;
    MoneyStore.refreshOverride = null;
    MoneyStore.readProfileOverride = null;
    MoneyStore.instapayFeeRate = 0.001;
  });

  test('his HSBC message is a transfer of 4,004 and a fee of 4', () async {
    MoneyStore.instapayFeeRate = 0.001;
    final MoneyStore s = await _signedIn(_Server());
    await _hsbc(s);
    final SmsIngestReport report = await _ingest(s);
    expect(report.written, 1);
    expect(s.data.entries.length, 2, reason: 'the transfer and its fee');
    final Entry spent = s.data.entries.first;
    expect(
      spent.type,
      'out',
      reason: 'the other end is a wallet number, not an account of his',
    );
    expect(spent.amount, 4004);
    expect(
      s.data.categoryOf(spent.categoryId)?.en,
      'Transfer',
      reason: 'it reads as a movement, and it counts as spending',
    );
    final Entry fee = s.data.entries.last;
    expect(fee.merchant, 'InstaPay fee');
    expect(fee.amount, 4);
    expect(fee.type, 'out');
    for (final Entry e in s.data.entries) {
      expect(e.categoryId, isNotEmpty);
    }
  });

  test('the account has the rows before anything is called recorded', () async {
    final _Server server = _Server();
    final MoneyStore s = await _signedIn(server);
    await _hsbc(s);
    await _ingest(s);
    await s.afterSave;
    expect(
      server.tables['entries']?.length,
      2,
      reason: 'both rows reach the account, not just the transfer',
    );
    expect(s.pendingWrites, 0);
    expect(s.refusedWrites, 0);
  });

  test(
    'an imported row the account refuses stays on the list and the dialog counts what landed',
    () async {
      // What happened on his phone: ten rows imported, refused by the account,
      // and taken off the list while the dialog said they had been added. The
      // row stays now, marked with the account's own sentence, and the count
      // the dialog shows is the ledger's.
      final _Server server = _Server(refuseEntries: true);
      final MoneyStore s = await _signedIn(server);
      await _hsbc(s);
      await s.afterSave;
      final List<ImportCandidate> list = s.scanImport(<SmsMessage>[
        SmsMessage(
          address: 'HSBC',
          body: _hsbcDebit,
          date: DateTime(2026, 12, 22, 9, 7),
          isOtpOnly: false,
        ),
      ]);
      expect(list.length, 1);
      expect(await s.commitImport(list), 1);
      await s.afterSave;
      expect(
        s.data.entries.length,
        2,
        reason: 'refused is not deleted: the rows stay where he can see them',
      );
      for (final Entry e in s.data.entries) {
        expect(s.rowRefused('entries', e.id), isTrue);
        expect(s.rowUploading('entries', e.id), isTrue);
      }
      expect(
        s.lastImportLanded,
        0,
        reason: 'the dialog counts what the account holds, not what was written',
      );
      expect(s.lastRefusedRows, 2);
      expect(s.syncNotice, contains('check constraint'));
    },
  );

  test(
    'IPN outward transfer and IPN inward transfer are both recognised, and the fee lands',
    () async {
      // HSBC writes the word in the middle. The recogniser wanted "IPN
      // transfer" side by side, so the transfer landed without its fee.
      expect(MoneyStore.isInstaPayMessage(_hsbcDebit), isTrue);
      expect(
        MoneyStore.isInstaPayMessage(
          'Your HSBC Account ********5001 was credited with IPN inward '
          'transfer for EGP 1.00 on 22-12-2026 01:12 from AHMED MOHAMED SAMIR '
          'MORSI HASSAN with reference 0d873ea8.',
        ),
        isTrue,
      );
      MoneyStore.instapayFeeRate = 0.001;
      final MoneyStore s = await _signedIn(_Server());
      await _hsbc(s);
      await _ingest(s);
      expect(s.data.entries.length, 2);
      expect(s.data.entries.first.type, 'out');
      expect(s.data.entries.first.amount, 4004);
      expect(s.data.entries.last.merchant, 'InstaPay fee');
      expect(s.data.entries.last.amount, 4);
      // Money coming in is not a fee he paid: the credit leg gets no fee row.
      await s.ingestSms(<SmsMessage>[
        SmsMessage(
          address: 'HSBC',
          body: 'Your HSBC Account ********5001 was credited with IPN inward '
              'transfer for EGP 1.00 on 22-12-2026 01:12 from AHMED MOHAMED '
              'SAMIR MORSI HASSAN with reference 0d873ea8.',
          date: DateTime(2026, 12, 22, 1, 12),
          isOtpOnly: false,
        ),
      ], fromInbox: true);
      final List<Entry> fees = s.data.entries
          .where((Entry e) => e.merchant == 'InstaPay fee')
          .toList();
      expect(fees.length, 1, reason: 'only the outgoing leg carries a fee');
    },
  );

  test('a writer with no engine connects the account before it writes', () async {
    // What the headless writer did: load, then write, with no engine - so the
    // row could go nowhere and the queue was thrown away behind it.
    SharedPreferences.setMockInitialValues(<String, Object>{
      MoneyStore.kSession: 'account',
      MoneyStore.kToken: 'token',
      MoneyStore.kEmail: 'ahmed@example.com',
    });
    final _Server server = _Server();
    final MoneyStore s = MoneyStore();
    await s.load();
    s.engineFactory = (Ledger l) => SyncEngine(ledger: l, remote: server);
    MoneyStore.pushOverride = () async => null;
    MoneyStore.refreshOverride = () async => null;
    MoneyStore.readProfileOverride = () async => <String, dynamic>{
      'id': 'u1',
      'display_name': 'Ahmed',
    };
    expect(s.engine, isNull, reason: 'the headless writer starts with none');
    await s.ensureAccountEngine();
    expect(s.engine, isNotNull, reason: 'the write has somewhere to go now');
    await _hsbc(s);
    await _ingest(s);
    expect(await s.automationLanded(s.data.entries), isTrue);
    expect(server.tables['entries']?.length, 2);
  });

  test('every transfer of the day gets its own fee, not just the first', () async {
    // His three transfers on 22 December: 1:16 (-2), 1:20 (-3) and 1:39 (-1).
    // Only the 1:39 one got a fee. The guard read "a fee on this day, on this
    // account, for this amount" and every small transfer costs the 0.50 floor,
    // so the first fee of the day swallowed the rest.
    MoneyStore.instapayFeeRate = 0.001;
    final MoneyStore s = await _signedIn(_Server());
    // His own case: the toggle is on for QNB, and every transfer out of it
    // should carry the fee.
    await s.saveAccount(
      Account(
        id: 'qnb',
        name: 'QNB',
        currency: 'EGP',
        kind: 'bank',
        opening: 100000,
        addInstapayFee: true,
      ),
    );
    final AutoBank qnb = s.auto.ensure('qnb', en: 'QNB');
    qnb.accountId = 'qnb';
    qnb.sms = true;
    qnb.senders.add('QNB');
    s.sms.sources.add(SmsSource(sender: 'qnb', accountId: 'qnb', name: 'QNB'));
    s.sms.armedAt = DateTime(2026, 12, 1);
    final List<DateTime> at = <DateTime>[
      DateTime(2026, 12, 22, 1, 16),
      DateTime(2026, 12, 22, 1, 20),
      DateTime(2026, 12, 22, 1, 39),
    ];
    final List<double> amounts = <double>[2, 3, 1];
    for (int i = 0; i < at.length; i++) {
      await s.ingestSms(<SmsMessage>[
        SmsMessage(
          address: 'QNB',
          body: 'IPN transfer sent with amount of EGP '
              '${amounts[i].toStringAsFixed(2)} on 22-12-2026 '
              'at ${at[i].hour}:${at[i].minute} to 0155 with reference '
              'r${i}00aa.',
          date: at[i],
          isOtpOnly: false,
        ),
      ], fromInbox: true);
    }
    final List<Entry> fees = s.data.entries
        .where((Entry e) => e.merchant == 'InstaPay fee')
        .toList();
    expect(fees.length, 3, reason: 'one fee for each transfer that paid one');
    for (final Entry fee in fees) {
      expect(fee.amount, 0.5, reason: 'the floor on a small transfer');
    }
    expect(
      fees.map((Entry e) => e.time).toSet().length,
      3,
      reason: 'each fee sits at the time of its own transfer',
    );
    // And a second read of the same message does not add a fourth.
    await s.ingestSms(<SmsMessage>[
      SmsMessage(
        address: 'QNB',
        body: 'IPN transfer sent with amount of EGP 2.00 on 22-12-2026 at 1:16 '
            'to 0155 with reference r000aa.',
        date: at[0],
        isOtpOnly: false,
      ),
    ], fromInbox: true);
    expect(
      s.data.entries.where((Entry e) => e.merchant == 'InstaPay fee').length,
      3,
    );
  });
}
