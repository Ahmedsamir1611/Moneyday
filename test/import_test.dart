/// The old-message import: it shows what it understood and writes only what he
/// ticked, and it never offers the same money twice.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/automation.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/sms_inbox.dart';
import 'package:moneyday/data/sms_ledger.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

SmsMessage msg(String sender, String body, {DateTime? at}) => SmsMessage(
  address: sender,
  body: body,
  date: at ?? DateTime(2026, 12, 15, 19, 40),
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the scan reads the old messages and writes nothing', () async {
    final MoneyStore s = await freshStore();
    s.data.accounts.add(
      Account(id: 'qnb', name: 'QNB', kind: 'bank', keys: <String>[]),
    );
    final AutoBank b = s.auto.ensure('qnb', en: 'QNB');
    b.accountId = 'qnb';
    b.senders.add('19666');

    final List<ImportCandidate> found = s.scanImport(<SmsMessage>[
      msg('19666', 'QNB: Purchase of EGP 250.00 at SPINNEYS on 14/12/2026.'),
      msg('19666', 'QNB: Purchase of EGP 90.00 at UBER on 15/12/2026.'),
      msg('99999', 'Something from a sender no bank lists, EGP 10.00.'),
    ]);

    expect(found.length, 2, reason: 'the stranger is not offered at all');
    expect(s.data.entries, isEmpty, reason: 'the scan is a look, not a write');
    expect(found.first.amount, 250);
    expect(found.first.merchant, 'SPINNEYS');
    expect(found.first.accountId, 'qnb');
    expect(found.first.dup, isFalse);
  });

  test('what is already in the ledger is marked, not offered', () async {
    final MoneyStore s = await freshStore();
    s.data.accounts.add(
      Account(id: 'qnb', name: 'QNB', kind: 'bank', keys: <String>[]),
    );
    final AutoBank b = s.auto.ensure('qnb', en: 'QNB');
    b.accountId = 'qnb';
    b.senders.add('19666');
    // The same money, typed by hand: the import must recognise it.
    s.data.entries.add(
      Entry(
        id: '1',
        date: '2026-12-14',
        amount: 250,
        type: 'out',
        accountId: 'qnb',
        merchant: 'Spinneys',
      ),
    );

    final List<ImportCandidate> found = s.scanImport(<SmsMessage>[
      msg('19666', 'QNB: Purchase of EGP 250.00 at SPINNEYS on 14/12/2026.'),
      msg('19666', 'QNB: Purchase of EGP 90.00 at UBER on 15/12/2026.'),
    ]);

    expect(found[0].dup, isTrue);
    expect(found[1].dup, isFalse);

    final int wrote = await s.commitImport(<ImportCandidate>[
      found[0],
      found[1],
    ]);
    expect(
      wrote,
      1,
      reason: 'the one already there is skipped even when ticked',
    );
    expect(s.data.entries.length, 2);
  });

  test(
    'a message with no account is shown with that reason and not written',
    () async {
      final MoneyStore s = await freshStore();
      s.data.accounts.add(
        Account(id: 'qnb', name: 'QNB', kind: 'bank', keys: <String>[]),
      );
      final AutoBank b = s.auto.ensure('qnb', en: 'QNB');
      b.senders.add(
        '19666',
      ); // accepts the sender, but is pointed at no account

      final List<ImportCandidate> found = s.scanImport(<SmsMessage>[
        msg('19666', 'QNB: Purchase of EGP 250.00 at SPINNEYS on 14/12/2026.'),
      ]);

      expect(found.single.noAccount, isTrue);
      expect(await s.commitImport(found), 0);
      expect(s.data.entries, isEmpty);
    },
  );
}
