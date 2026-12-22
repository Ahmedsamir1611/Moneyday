/// What the import writes has to reach his account, not only the screen.
///
/// The save path sends a row the account does not have only when this device
/// made it here. The import wrote rows without ever saying so, and the save
/// path then treated them as leftovers of an old copy and dropped them - so a
/// message could be imported, shown, and never be in his ledger.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/automation.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/sms_inbox.dart';
import 'package:moneyday/data/sms_ledger.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync.dart';
import 'package:shared_preferences/shared_preferences.dart';

SmsMessage _msg(String sender, String body, {DateTime? at}) => SmsMessage(
  address: sender,
  body: body,
  date: at ?? DateTime(2026, 12, 15, 19, 40),
  isOtpOnly: false,
);

/// The account as his document carries it: the seven keys, each a JSON string,
/// the entries in the web app's array shape.
Map<String, dynamic> _accountCopy() => <String, dynamic>{
  'money-tracker.settings.v1': jsonEncode(<String, dynamic>{'monthStart': 25}),
  'money-tracker.accounts.v1': jsonEncode(<dynamic>[
    <dynamic>['a1', 'Cash', 'cash', 50.0, ''],
    <dynamic>['a2', 'CIB', 'bank', 0.0, ''],
  ]),
  'money-tracker.categories.v1': jsonEncode(<dynamic>[
    <dynamic>['c1', 'Groceries', 'بقالة', ''],
  ]),
  'money-tracker.entries.v1': jsonEncode(<dynamic>[
    <dynamic>[
      1,
      '20261129',
      0,
      31894,
      'c1',
      'a1',
      'Sample purchase',
      '0',
      'Talabat',
      '21:10',
      <dynamic>[],
    ],
  ]),
  'money-tracker.bills.v1': jsonEncode(<dynamic>[]),
  'money-tracker.budgets.v1': jsonEncode(<String, dynamic>{}),
  'money-tracker.goals.v1': jsonEncode(<dynamic>[]),
};

Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kSession: 'account',
    MoneyStore.kAccounts: jsonEncode(<Map<String, dynamic>>[
      <String, dynamic>{'id': 'a2', 'name': 'CIB', 'kind': 'bank'},
    ]),
  });
  final MoneyStore s = MoneyStore();
  await s.load();
  s.data.accounts.removeWhere((Account a) => a.id != 'a2');
  s.data.entries.clear();
  s.auto.banks.clear();
  final AutoBank b = s.auto.ensure('cib', en: 'CIB');
  b.accountId = 'a2';
  b.senders.add('CIB');
  s.noteAccountCopy(decodePayload(_accountCopy()));
  return s;
}

Map<String, dynamic> _outgoing(MoneyStore s) {
  final Map<String, dynamic> raw = _accountCopy();
  return payloadForWrite(
    rawRemote: raw,
    decodedRemote: decodePayload(raw),
    local: s.localPayloadForAccount(),
    newRows: s.newRows,
    categoriesChanged: s.categoriesDirty,
    settingsChanged: s.settingsChanged,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'an imported message is in the payload the account would be sent',
    () async {
      final MoneyStore s = await _store();
      final List<ImportCandidate> found = s.scanImport(<SmsMessage>[
        _msg('CIB', 'CIB: Purchase of EGP 250.00 at SPINNEYS on 14/12/2026.'),
        _msg('CIB', 'CIB: Purchase of EGP 90.00 at UBER on 15/12/2026.'),
      ]);
      expect(found.length, 2);
      final int wrote = await s.commitImport(found);
      expect(wrote, 2, reason: 'both were tickable and written here');

      final Map<String, dynamic> out = _outgoing(s);
      final String sent = (out['money-tracker.entries.v1'] as String?) ?? '';
      expect(sent, isNotEmpty, reason: 'the entries key has to travel');
      final List<dynamic> rows = jsonDecode(sent) as List<dynamic>;
      expect(
        rows.length,
        3,
        reason: 'his own row, plus the two the import just wrote',
      );
      // A web row is an array, a row the app made is an object: both name their
      // id in the first place they carry one.
      String idOf(dynamic r) => r is List ? '${r[0]}' : '${(r as Map)['id']}';
      final String ids = rows.map(idOf).join(',');
      for (final Entry e in s.data.entries) {
        expect(
          ids,
          contains('${e.id}'),
          reason: 'entry ${e.id} was written here and must travel',
        );
      }
    },
  );

  test('without the mark the same row is dropped, which is the bug', () async {
    final MoneyStore s = await _store();
    await s.commitImport(
      s.scanImport(<SmsMessage>[
        _msg('CIB', 'CIB: Purchase of EGP 250.00 at SPINNEYS on 14/12/2026.'),
      ]),
    );
    final Map<String, dynamic> raw = _accountCopy();
    // The save path as it was: a row the account does not have, and that the
    // device never claimed as its own, is a leftover and is dropped.
    final Map<String, dynamic> blind = payloadForWrite(
      rawRemote: raw,
      decodedRemote: decodePayload(raw),
      local: s.localPayloadForAccount(),
      newRows: const <String, Set<String>>{},
      categoriesChanged: false,
      settingsChanged: <String>{},
    );
    final List<dynamic> rows = jsonDecode(
      blind['money-tracker.entries.v1'] as String,
    ) as List<dynamic>;
    expect(
      rows.length,
      1,
      reason: 'this is what he saw: the import writes, the save drops it',
    );
  });

  test('a message already imported is not offered again, and one whose row '
      'never reached the ledger is', () async {
    final MoneyStore s = await _store();
    final SmsMessage one = _msg(
      'CIB',
      'CIB: Purchase of EGP 250.00 at SPINNEYS on 14/12/2026.',
    );
    await s.commitImport(s.scanImport(<SmsMessage>[one]));
    expect(
      s.scanImport(<SmsMessage>[one]).single.dup,
      isTrue,
      reason: 'the same money is not offered twice',
    );

    // The row it wrote is gone - the case where a save dropped it, or he
    // deleted it. The message is money that is not in the ledger, so it has to
    // be offered again rather than remembered as done.
    s.data.entries.clear();
    expect(
      s.scanImport(<SmsMessage>[one]).single.dup,
      isFalse,
      reason: 'imported once, then lost, must be importable again',
    );
  });
}
