/// The writer that runs while the app is closed.
///
/// It is the only path that can lose a message outright: the phone hands it
/// over, waits for the answer, and stops the engine the moment it returns. The
/// row has to be on the account before the phone's copy is thrown away, and a
/// message the account refuses has to stay on the phone and say so.
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/remote.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/supabase.dart';
import 'package:moneyday/sms_background.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _hsbcDebit =
    'Your HSBC Account ****5001 was debited with IPN outward transfer for EGP '
    '4,004.00 on 22-12-2026 09:07 to 0155 with reference a169aeef. For further '
    'details, please contact HSBC call centre';

class _Server implements Remote {
  _Server({this.refuseEntries = false}) {
    // The account as the database holds it: the phone reads nothing else.
    tables['accounts'] = <String, Row>{
      'a1': <String, dynamic>{
        'id': 'a1',
        'name': 'HSBC',
        'currency': 'EGP',
        'kind': 'bank',
        'opening': 0,
        'add_instapay_fee': true,
        'rev': 1,
        'updated_at': '2026-12-01T00:00:00.000Z',
      },
    };
  }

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

/// The phone's side: what it is holding, and what the writer told it.
class _Phone {
  bool holding = true;
  bool cleared = false;
  String outcome = '';

  Future<Object?> handle(MethodCall call) async {
    switch (call.method) {
      case 'peekQueue':
        if (!holding) return '[]';
        return jsonEncode(<Map<String, dynamic>>[
          <String, dynamic>{
            'address': 'HSBC',
            'body': _hsbcDebit,
            'date': DateTime(2026, 12, 22, 9, 7).millisecondsSinceEpoch,
          },
        ]);
      case 'clearQueue':
        cleared = true;
        holding = false;
        return true;
      case 'setOutcome':
        outcome = '${(call.arguments as Map)['text'] ?? ''}';
        return true;
      case 'finished':
        return true;
    }
    return null;
  }
}

Future<_Phone> _start(_Server server) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kSession: 'account',
    MoneyStore.kToken: 'token',
    MoneyStore.kEmail: 'ahmed@example.com',
    MoneyStore.kAuto: jsonEncode(<dynamic>[
      <String, dynamic>{
        'id': 'hsbc',
        'en': 'HSBC',
        'ar': 'HSBC',
        'senders': <String>['HSBC'],
        'pkgs': <String>[],
        'rules': <dynamic>[],
        'sms': true,
        'acct': 'a1',
      },
    ]),
    MoneyStore.kSms: jsonEncode(<String, dynamic>{
      'armed': '2026-12-01T00:00:00.000',
    }),
  });
  final _Phone phone = _Phone();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
    const MethodChannel('moneyday/sms'),
    phone.handle,
  );
  remoteForTest = server;
  MoneyStore.readProfileOverride = () async => <String, dynamic>{
    'id': 'u1',
    'display_name': 'Ahmed',
  };
  MoneyStore.pushOverride = () async => null;
  return phone;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    remoteForTest = null;
    MoneyStore.readProfileOverride = null;
    MoneyStore.pushOverride = null;
    MoneyStore.refreshOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('moneyday/sms'), null);
  });

  test(
    'the background writer puts the row on the account before the queue is cleared',
    () async {
      final _Server server = _Server();
      final _Phone phone = await _start(server);
      await smsBackgroundMain();
      expect(
        server.tables['entries']?.length,
        2,
        reason: 'the transfer and its fee are on the account',
      );
      expect(phone.cleared, isTrue, reason: 'the phone may drop its copy now');
      expect(phone.outcome, isNot(contains('Not saved')));
    },
  );

  test(
    'a message the account refuses keeps its place on the phone and says it was not saved',
    () async {
      final _Server server = _Server(refuseEntries: true);
      final _Phone phone = await _start(server);
      await smsBackgroundMain();
      expect(
        phone.cleared,
        isFalse,
        reason: 'the message stays on the phone for the next open',
      );
      expect(phone.outcome.toLowerCase(), contains('not saved'));
    },
  );
}
