/// The rows the app writes have to be rows the table accepts.
///
/// The database holds three rules on `entries`, and the app broke two of them on
/// every automation write, on every build, while a typed row went through:
///
///   constraint entries_source_known  check (source in ('','sms'))
///   constraint entries_xfer_has_two  check ((kind = 'xfer') = (to_account_id is not null))
///   constraint entries_xfer_two_ends check (to_account_id is null or to_account_id <> account_id)
///
/// The refusals read "new row for relation entries violates check constraint
/// entries_source_known · Bad Request [23514]", and that is why ten imported
/// rows and a 4,004 debit were written, refused and lost. These tests check the
/// payload every path sends against the rules themselves.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/automation.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/remote.dart';
import 'package:moneyday/data/row_map.dart';
import 'package:moneyday/data/sms_inbox.dart';
import 'package:moneyday/data/sms_ledger.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _outward =
    'Your HSBC Account ****5001 was debited with IPN outward transfer for EGP '
    '4,004.00 on 22-12-2026 09:07 to 0155 with reference a169aeef. For further '
    'details, please contact HSBC call centre';

const String _toHisOwnQnb =
    'Your HSBC Account ****5001 was debited with IPN outward transfer for EGP '
    '250.00 on 22-12-2026 10:00 to QNB 4821 with reference b7c1d2e3.';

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

/// The three rules, as the table states them. A row that fails one of these is
/// a row the account refuses with 23514, whatever the app believes.
void expectTheTableAccepts(Entry e) {
  final Row row = entryRow(e);
  expect(
    <String>['', 'sms'],
    contains(row['source']),
    reason: 'entries_source_known: source is "" or "sms", never the app\'s detail',
  );
  expect(
    <String>['out', 'in', 'xfer'],
    contains(row['kind']),
    reason: 'the kind check',
  );
  expect(
    row['kind'] == 'xfer',
    row['to_account_id'] != null,
    reason: 'entries_xfer_has_two: a transfer names the account it went to',
  );
  if (row['to_account_id'] != null) {
    expect(
      row['to_account_id'],
      isNot(row['account_id']),
      reason: 'entries_xfer_two_ends',
    );
  }
  expect(row['occurred_on'], matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
  expect(row['account_id'], isNotNull, reason: 'account_id is not null');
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
  await s.saveAccount(
    Account(id: 'a1', name: 'HSBC', currency: 'EGP', kind: 'bank',
        opening: 100000, addInstapayFee: true),
  );
  await s.saveAccount(
    Account(id: 'a2', name: 'QNB', currency: 'EGP', kind: 'bank',
        opening: 5000, keys: <String>['4821']),
  );
  await s.afterSave;
  final AutoBank bank = s.auto.ensure('hsbc', en: 'HSBC');
  bank.accountId = 'a1';
  bank.sms = true;
  bank.senders.add('HSBC');
  // The sender is what decides which account a message is filed into. A name
  // inside the message ("to QNB 4821") is the other end, never the side it
  // came out of.
  s.sms.sources.add(SmsSource(sender: 'hsbc', accountId: 'a1', name: 'HSBC'));
  s.sms.armedAt = DateTime(2026, 12, 1);
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    MoneyStore.pushOverride = null;
    MoneyStore.refreshOverride = null;
    MoneyStore.readProfileOverride = null;
    MoneyStore.instapayFeeRate = 0.001;
  });

  test('a typed row is a row the table accepts', () async {
    final MoneyStore s = await _signedIn(_Server());
    final Entry e = Entry(
      id: 'e1',
      date: '2026-12-22',
      amount: 50,
      type: 'out',
      accountId: 'a1',
      categoryId: 'other',
    );
    expectTheTableAccepts(e);
    // And the same through the store's own save.
    await s.upsertEntry(e);
    expectTheTableAccepts(s.data.entries.firstWhere((Entry x) => x.id == 'e1'));
  });

  test('a live message and its fee are rows the table accepts', () async {
    MoneyStore.instapayFeeRate = 0.001;
    final MoneyStore s = await _signedIn(_Server());
    await s.ingestSms(<SmsMessage>[
      SmsMessage(
        address: 'HSBC',
        body: _outward,
        date: DateTime(2026, 12, 22, 9, 7),
        isOtpOnly: false,
      ),
    ], fromInbox: true);
    expect(s.data.entries.length, 2);
    for (final Entry e in s.data.entries) {
      expectTheTableAccepts(e);
    }
    // The message names a wallet number, not one of his accounts: money spent,
    // and the fee on it is an expense too.
    expect(s.data.entries.first.type, 'out');
    expect(s.data.entries.last.merchant, 'InstaPay fee');
    expect(s.data.entries.last.type, 'out');
  });

  test('an imported message is the same row the live reader writes', () async {
    final MoneyStore live = await _signedIn(_Server());
    await live.ingestSms(<SmsMessage>[
      SmsMessage(
        address: 'HSBC',
        body: _outward,
        date: DateTime(2026, 12, 22, 9, 7),
        isOtpOnly: false,
      ),
    ], fromInbox: true);

    final MoneyStore imported = await _signedIn(_Server());
    final List<ImportCandidate> list = imported.scanImport(<SmsMessage>[
      SmsMessage(
        address: 'HSBC',
        body: _outward,
        date: DateTime(2026, 12, 22, 9, 7),
        isOtpOnly: false,
      ),
    ]);
    expect(list.length, 1);
    expect(await imported.commitImport(list), 1);
    for (final Entry e in imported.data.entries) {
      expectTheTableAccepts(e);
    }
    String shape(Entry e) => '${e.type}|${e.amount}|${e.merchant}|'
        '${e.categoryId}|${e.toAccountId}';
    expect(
      imported.data.entries.map(shape).toList(),
      live.data.entries.map(shape).toList(),
      reason: 'one classification, two ways in',
    );
  });

  test('a transfer to another account of his is a transfer, and only then',
      () async {
    final MoneyStore s = await _signedIn(_Server());
    await s.ingestSms(<SmsMessage>[
      SmsMessage(
        address: 'HSBC',
        body: _toHisOwnQnb,
        date: DateTime(2026, 12, 22, 10, 0),
        isOtpOnly: false,
      ),
    ], fromInbox: true);
    final Entry xfer = s.data.entries.first;
    expect(xfer.type, 'xfer', reason: 'the message names his QNB account');
    expect(xfer.toAccountId, 'a2');
    expectTheTableAccepts(xfer);
    for (final Entry e in s.data.entries) {
      expectTheTableAccepts(e);
    }
  });

  test('a beneficiary he cannot match is money spent, not a transfer', () async {
    final MoneyStore s = await _signedIn(_Server());
    await s.ingestSms(<SmsMessage>[
      SmsMessage(
        address: 'HSBC',
        body: 'Your HSBC Account ****5001 was debited with IPN outward transfer '
            'for EGP 700.00 on 22-12-2026 11:00 to MOSTAFA HASSAN 01012345678 '
            'with reference c1d2e3f4.',
        date: DateTime(2026, 12, 22, 11, 0),
        isOtpOnly: false,
      ),
    ], fromInbox: true);
    final Entry e = s.data.entries.first;
    expect(e.type, 'out', reason: 'a person is not one of his accounts');
    expect(e.toAccountId, isEmpty);
    expectTheTableAccepts(e);
  });

  test('a row an older build left refused is asked for again, with its row', () async {
    // Every automation row written before this build carried a source the table
    // does not allow. Those rows are on his phone, marked "not on the account".
    // The next launch sends the row as it stands now instead of the bytes that
    // were refused, so the fix reaches the rows it was written for.
    final _Server server = _Server();
    final MoneyStore s = await _signedIn(server);
    await s.ingestSms(<SmsMessage>[
      SmsMessage(
        address: 'HSBC',
        body: _outward,
        date: DateTime(2026, 12, 22, 9, 7),
        isOtpOnly: false,
      ),
    ], fromInbox: true);
    await s.afterSave;
    final int rows = s.data.entries.length;
    expect(rows, greaterThan(0));
    final Entry first = s.data.entries.first;
    // Stand in for the old build: the parked operation holds a source the table
    // refuses, and the row is marked as refused.
    final Ledger l = s.ledgerCache!;
    l.outbox.clear();
    l.outbox.add(
      SyncOp(
        id: 'old-op',
        table: 'entries',
        kind: TableOp.insert,
        row: <String, dynamic>{
          ...entryRow(first),
          'source': 'sms|review|HSBC|2026-12-22T09:07:00.000',
        },
        match: <String, dynamic>{'id': entryRow(first)['id']},
      )..parked = true,
    );
    expect(await s.refreshParkedRows(), 1, reason: 'the row changed');
    expect(
      l.outbox.first.row['source'],
      'sms',
      reason: 'the payload is the row as it stands, not the refused copy',
    );
  });

  test('the review flag lives in the rules, and survives a reload', () async {
    // `source` takes only '' or 'sms', so the flag that says "this row needs
    // him" cannot travel in the row. It travels in the automation object the
    // profile already holds, which is a column that exists: no change to the
    // table, and the flag is still there after the row is read back.
    final MoneyStore s = await _signedIn(_Server());
    await s.ingestSms(<SmsMessage>[
      SmsMessage(
        address: 'HSBC',
        body: _outward,
        date: DateTime(2026, 12, 22, 9, 7),
        isOtpOnly: false,
      ),
    ], fromInbox: true);
    final Entry e = s.data.entries.first;
    expect(entryRow(e)['source'], 'sms', reason: 'the column takes one value');
    expect(s.sms.review, contains(e.id), reason: 'the flag is in the rules');
    expect(
      (s.sms.toJson()['review'] as List<dynamic>).map((dynamic v) => '$v'),
      contains(e.id),
      reason: 'and it is in what the profile holds',
    );
    // What a reload from the account looks like: the row comes back with the
    // plain source the column allowed.
    s.data.entries[0] = e.copyWith(source: 'sms');
    expect(
      s.sms.review,
      contains(e.id),
      reason: 'the review list still knows about it',
    );
    // The section on the page is the rows that need an ACCOUNT. This row is on
    // his account, so it is not there: a row that already moved money is not a
    // question, and the card's own sentence would be false about it.
    expect(
      s.smsNeedsReview.map((Entry x) => x.id),
      isNot(contains(e.id)),
      reason: 'a row with an account does not wait to be placed',
    );
    await s.setEntryAccount(e.id, 'a2');
    expect(s.sms.review, isNot(contains(e.id)));
    expect(s.smsNeedsReview, isEmpty);
  });
}
