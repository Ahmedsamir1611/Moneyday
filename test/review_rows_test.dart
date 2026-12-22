/// The rows that need an account, and nothing else.
///
/// He photographed one on the Automation page: a transfer that was already
/// recorded, sitting under "rows that need an account" with a Pick account
/// button, asking him to place money that had already moved. The card's own
/// sentence says no balance moved - which was not true of that row.
///
/// Two rules came out of that: the list holds only rows that really have no
/// account, and a row he clears himself stays cleared.

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/automation.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/remote.dart';
import 'package:moneyday/data/sms_inbox.dart';
import 'package:moneyday/data/sms_ledger.dart';
import 'package:moneyday/data/sms_parse.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// His own message, verbatim: an IPN outward transfer from HSBC.
const String _hsbcDebit =
    'Your HSBC Account ****5001 was debited with IPN outward transfer for EGP '
    '4,004.00 on 22-12-2026 09:07 to 0155 with reference a169aeef. For further '
    'details, please contact HSBC call centre';

/// His own message, verbatim: an IPN credit.
const String _credit =
    'Your HSBC Account ********5001 was credited with IPN inward transfer for '
    'EGP 1.00 on 22-12-2026 01:12 from AHMED MOHAMED SAMIR MORSI HASSAN with '
    'reference 0d873ea8.';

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

/// The sender is on the bank's list, so its messages are read - but the bank
/// points at no account of his, which is the row that waits on the list.
Future<void> _hsbcWithNoAccount(MoneyStore s) async {
  // A ledger with no account at all holds every message instead of writing
  // one, so there is an account - just not one this bank points at.
  await s.saveAccount(
    Account(id: 'c1', name: 'Cash', currency: 'EGP', kind: 'cash'),
  );
  final AutoBank bank = s.auto.ensure('hsbc', en: 'HSBC');
  bank.accountId = '';
  bank.sms = true;
  bank.senders.add('HSBC');
  s.sms.armedAt = DateTime(2026, 12, 1);
}

/// The same sender, pointed at an account of his.
Future<void> _hsbcIntoAccount(MoneyStore s) async {
  await s.saveAccount(
    Account(
      id: 'a1',
      name: 'HSBC',
      currency: 'EGP',
      kind: 'bank',
      addInstapayFee: true,
    ),
  );
  final AutoBank bank = s.auto.ensure('hsbc', en: 'HSBC');
  bank.accountId = 'a1';
  bank.sms = true;
  bank.senders.add('HSBC');
  s.sms.armedAt = DateTime(2026, 12, 1);
}

SmsMessage _message({String? body}) => SmsMessage(
  address: 'HSBC',
  body: body ?? _hsbcDebit,
  date: DateTime(2026, 12, 22, 9, 7),
  isOtpOnly: false,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    MoneyStore.pushOverride = null;
    MoneyStore.refreshOverride = null;
    MoneyStore.readProfileOverride = null;
    MoneyStore.instapayFeeRate = 0.001;
  });

  test('a recorded message is not on the list that needs an account', () async {
    final MoneyStore s = await _signedIn(_Server());
    await _hsbcIntoAccount(s);
    final SmsIngestReport report = await s.ingestSms(
      <SmsMessage>[_message()],
      fromInbox: true,
    );
    expect(report.written, 1);
    expect(s.data.entries, isNotEmpty);
    expect(
      s.smsNeedsReview,
      isEmpty,
      reason: 'the row is on his account: nothing here needs an account',
    );

    // Reading the same inbox again does not put it back.
    await s.ingestSms(<SmsMessage>[_message()], fromInbox: true);
    expect(s.smsNeedsReview, isEmpty);
    expect(
      s.data.entries.length,
      2,
      reason: 'the transfer and its fee, written once',
    );
  });

  Entry _orphan(MoneyStore s, String id) {
    final Entry e = Entry(
      id: id,
      date: '2026-12-22',
      amount: 1.5,
      type: 'in',
      accountId: '',
      merchant: 'AHMED MOHAMED SAMIR MORSI HASSAN',
      description: _credit,
      month: '2026-12',
      time: '01:12',
      categoryId: s.data.categories.isEmpty ? '' : s.data.categories.first.id,
      source: 'sms|review|HSBC|2026-12-22T01:12:00.000',
    );
    s.data.entries.add(e);
    s.sms.review.add(id);
    return e;
  }

  test('a row with no account is on the list, and clearing it stays cleared',
      () async {
    final MoneyStore s = await _signedIn(_Server());
    await _hsbcIntoAccount(s);
    final Entry row = _orphan(s, 'e-orphan-1');
    expect(s.smsNeedsReview.length, 1, reason: 'one row, and it has no account');
    expect(s.smsNeedsReview.first.id, row.id);

    // The account's copy answers in the test with a refusal; the row on this
    // phone goes regardless, and the tombstone keeps it from coming back.
    await s.dismissReviewRow(row.id);
    expect(
      s.data.entries.any((Entry e) => e.id == row.id),
      isFalse,
      reason: 'he cleared it, so the row goes',
    );
    expect(s.smsNeedsReview, isEmpty);
  });

  test('a message he cleared is not written again on the next read', () async {
    final MoneyStore s = await _signedIn(_Server());
    await _hsbcIntoAccount(s);
    // The message that wrote the row, so the dismissal can be tied to it.
    const String body = _credit;
    final Entry row = _orphan(s, 'e-orphan-2');
    s.sms.written[s.smsTxKey(parseSms('HSBC', body))] = row.id;
    await s.dismissReviewRow(row.id);

    final SmsIngestReport again = await s.ingestSms(
      <SmsMessage>[_message(body: body)],
      fromInbox: true,
    );
    expect(again.written, 0);
    expect(again.dismissed, 1, reason: 'left alone, and counted');
    expect(s.smsNeedsReview, isEmpty);

    final List<ImportCandidate> offered = s.scanImport(
      <SmsMessage>[_message(body: body)],
    );
    expect(offered, isEmpty);
  });

  test('the dismissal is remembered after a reload', () async {
    final MoneyStore s = await _signedIn(_Server());
    await _hsbcIntoAccount(s);
    final Entry row = _orphan(s, 'e-orphan-3');
    s.sms.written[s.smsTxKey(parseSms('HSBC', _credit))] = row.id;
    await s.dismissReviewRow(row.id);

    // The rules are stored as one jsonb and read back the same way: the
    // dismissal has to survive that round trip, or the next launch forgets it
    // and the message writes itself again.
    final Map<String, dynamic> stored = s.sms.toJson();
    expect(stored['dismissed'], isNotEmpty);
    final SmsLedger back = SmsLedger()..load(stored);
    expect(
      back.dismissed,
      isNotEmpty,
      reason: 'the dismissal travels with the rules',
    );
  });
}
