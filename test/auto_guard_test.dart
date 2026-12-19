/// The automation's guard rails, asserted rather than eyeballed.
///
/// The bug these cover: opening the Automation page read the whole message
/// store and wrote it into the ledger, with no cutoff, no duplicate check
/// against the ledger and nothing marking the rows it made.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/automation.dart';
import 'package:moneyday/data/ids.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/sms_inbox.dart';
import 'package:moneyday/data/sms_ledger.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

SmsMessage msg(String sender, String body, {DateTime? at}) => SmsMessage(
  address: sender,
  body: body,
  date: at ?? DateTime.now(),
  isOtpOnly: false,
);

Future<MoneyStore> freshStore() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  s.data.accounts.clear();
  s.data.entries.clear();
  s.auto.banks.clear();
  return s;
}

/// What adding a bank on the Automation page does.
void addBank(
  MoneyStore s,
  String id,
  String name,
  String accountId, {
  List<String> senders = const <String>[],
}) {
  final AutoBank b = s.auto.ensure(id, en: name);
  b.accountId = accountId;
  for (final String v in senders) {
    if (!b.accepts(v)) b.senders.add(v);
  }
}

Future<MoneyStore> ready() async {
  final MoneyStore s = await freshStore();
  s.data.accounts.add(Account(id: 'hsbc', name: 'HSBC', kind: 'bank'));
  addBank(s, 'hsbc', 'HSBC', 'hsbc', senders: <String>['hsbc']);
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'arming gates a bulk read: a message from before it is never written',
    () async {
      final MoneyStore s = await ready();
      s.sms.armedAt = DateTime(2026, 12, 17, 12);
      final SmsIngestReport r = await s.ingestSms(<SmsMessage>[
        msg(
          'HSBC',
          'HSBC: Purchase of EGP 300.00 at AMAZON on 14/12/2026.',
          at: DateTime(2026, 12, 14, 10),
        ),
      ], fromInbox: true);
      expect(r.written, 0, reason: 'history is the import list\'s business');
      expect(s.data.entries, isEmpty);
      expect(
        s.sms.held,
        isEmpty,
        reason: 'not held either: it is an import candidate, not a question',
      );
    },
  );

  test(
    'arming does not gate a message the phone hands over as it arrives',
    () async {
      final MoneyStore s = await ready();
      s.sms.armedAt = DateTime(2026, 12, 17, 12);
      final SmsIngestReport r = await s.ingestSms(<SmsMessage>[
        msg(
          'HSBC',
          'HSBC: Purchase of EGP 300.00 at AMAZON.',
          at: DateTime(2026, 12, 17, 12, 5),
        ),
      ]);
      expect(r.written, 1);
      expect(s.data.entries.single.amount, 300);
    },
  );

  test('a row he typed at another merchant is not treated as the same purchase', () async {
    final MoneyStore s = await ready();
    // A row that is already his, in the app's own shape: same day, amount,
    // direction and account as the message below, different merchant.
    s.data.entries.add(
      Entry(
        id: '9001',
        date: '2026-12-17',
        amount: 300,
        type: 'out',
        accountId: 'hsbc',
        merchant: 'Something he typed',
        month: '2026-12',
        time: '09:00',
      ),
    );
    final SmsIngestReport r = await s.ingestSms(<SmsMessage>[
      msg(
        'HSBC',
        'HSBC: Purchase of EGP 300.00 at AMAZON.',
        at: DateTime(2026, 12, 17, 12, 5),
      ),
    ]);
    // The merchant is part of a purchase's identity: a row he typed at another
    // merchant is not this message's row. The trade is that a hand-typed row
    // for the same purchase now sits beside the message's row.
    expect(r.written, 1);
    expect(s.data.entries.length, 2);
  });

  test('a row the automation writes says where it came from', () async {
    final MoneyStore s = await ready();
    await s.ingestSms(<SmsMessage>[
      msg(
        'HSBC',
        'HSBC: Purchase of EGP 300.00 at AMAZON.',
        at: DateTime(2026, 12, 17, 12, 5),
      ),
    ]);
    final Entry e = s.data.entries.single;
    expect(
      e.source.startsWith('sms|'),
      isTrue,
      reason: 'the marker goes into the document, not just the phone',
    );
    expect(e.source.contains('HSBC'), isTrue, reason: 'it names the sender');
    expect(
      e.source.split('|').last,
      contains('2026-12-17'),
      reason: 'and the message date',
    );
    // The marker survives a save and a read.
    final Entry back = Entry.fromJson(e.toJson());
    expect(back.source, e.source);
  });

  test('the merchant decides the category', () async {
    final MoneyStore s = await ready();
    await s.ingestSms(<SmsMessage>[
      msg(
        'HSBC',
        'HSBC: Purchase of EGP 486.50 at CARREFOUR.',
        at: DateTime(2026, 12, 17, 12, 5),
      ),
    ]);
    final Entry e = s.data.entries.single;
    expect(
      e.categoryId,
      'groceries',
      reason: 'Carrefour goes to groceries without him saying so',
    );
  });

  test('the rows it wrote can be listed and removed in one action', () async {
    final MoneyStore s = await ready();
    await s.ingestSms(<SmsMessage>[
      msg(
        'HSBC',
        'HSBC: Purchase of EGP 300.00 at AMAZON.',
        at: DateTime(2026, 12, 17, 12, 5),
      ),
      msg(
        'HSBC',
        'HSBC: Purchase of EGP 75.00 at UBER.',
        at: DateTime(2026, 12, 17, 12, 6),
      ),
    ]);
    expect(s.data.entries.length, 2);
    expect(
      s.autoWrittenEntries.length,
      2,
      reason: 'the map is the only record of which rows it made',
    );
    final int removed = await s.removeAutoWrittenEntries();
    expect(removed, 2);
    expect(s.data.entries, isEmpty);
    expect(s.autoWrittenEntries, isEmpty);
  });

  test('a new id collides with nothing, in either shape, parsed or not', () async {
    final MoneyStore s = await freshStore();
    // His rows in the web's array shape, and one object row: the account's copy
    // holds both, and a new id must clear both. It used to be one more than the
    // highest number in either shape; a row now carries the id the phone made
    // for it, so what matters is that it is one of ours and that it is new.
    s.applyAccountDocument(<String, dynamic>{
      'rev': 221,
      'data': <String, dynamic>{
        'money-tracker.entries.v1': jsonEncode(<dynamic>[
          <dynamic>[71, 20261216, 0, 4600, '4', '5', 'Coda-Payments'],
          <String, dynamic>{
            'id': 90,
            'd': '2026-12-05',
            'a': 2000.0,
            't': 'in',
            'ac': 'a2',
            'm': 'InstaPay',
          },
        ]),
      },
    });
    final String made = s.nextEntryId();
    expect(isUuid(made), isTrue, reason: 'an id this app made is a uuid');
    expect(made, isNot('71'));
    expect(made, isNot('90'));
    expect(s.nextEntryId(), isNot(made), reason: 'two rows never share one');
  });

  test('two different references are two purchases, not one', () async {
    final MoneyStore s = await ready();
    await s.ingestSms(<SmsMessage>[
      msg(
        'HSBC',
        'HSBC: Purchase of EGP 250.00 at SPINNEYS ref 8841.',
        at: DateTime(2026, 12, 17, 12, 5),
      ),
      msg(
        'HSBC',
        'HSBC: Purchase of EGP 250.00 at CARREFOUR ref 8842.',
        at: DateTime(2026, 12, 17, 12, 6),
      ),
    ]);
    expect(s.data.entries.length, 2);
  });
}
