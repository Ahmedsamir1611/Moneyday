/// Which account a bank message lands on.
///
/// The tester's screen: a message from "QNB Egypt" was filed under "National
/// Bank of Egypt" - a bank he does not even have - and the row was labelled
/// with it. The amount, the date and the direction were right; only the bank
/// and the account were wrong.
///
/// The rule these cases hold: a name that names one of his accounts is that
/// account; a word two banks share never decides on its own; the bank shown is
/// his account's, never one out of the registry; and the message's own words
/// travel with the row.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sms_inbox.dart';
import 'package:moneyday/data/sms_ledger.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  MoneyStore.pushOverride = () async => null;
  MoneyStore.refreshOverride = () async => null;
  s.data = MoneyData(
    settings: Settings(lang: 'en', currency: 'EGP'),
    accounts: <Account>[
      Account(
        id: 'qnb',
        name: 'QNB',
        kind: 'bank',
        currency: 'EGP',
        keys: <String>['qnb'],
      ),
    ],
    categories: <Category>[],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[],
    entries: <Entry>[],
    month: '2026-12',
  );
  return s;
}

SmsMessage _msg(String address, String body) => SmsMessage(
  address: address,
  body: body,
  date: DateTime(2026, 12, 20, 10, 30),
  isOtpOnly: false,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    MoneyStore.pushOverride = null;
    MoneyStore.refreshOverride = null;
  });

  _accountNameCases();

  test('a QNB message lands on the QNB account and never names another bank', () async {
    final MoneyStore s = await _store();
    await s.ingestSms(<SmsMessage>[
      _msg('QNB Egypt', 'QNB Egypt: Purchase of EGP 70.00 at METRO on 20/12'),
    ]);

    expect(s.data.entries.length, 1);
    final Entry e = s.data.entries.single;
    expect(e.accountId, 'qnb', reason: 'the account that owns the message');
    expect(e.amount, 70);
    expect(e.merchant.toUpperCase(), contains('METRO'));
    // The message itself travels with the row.
    expect(e.description, contains('QNB Egypt'));
    expect(e.description, contains('METRO'));
  });

  test('a word two banks share never decides on its own', () async {
    final MoneyStore s = await _store();
    s.data.accounts.add(
      Account(
        id: 'other',
        name: 'Second bank',
        kind: 'bank',
        currency: 'EGP',
        keys: <String>['alahli'],
      ),
    );
    final AccountMatch m = s.data.matchAccount('QNB Egypt transfer to الأهلي');
    expect(m.account, isNotNull);
    expect(
      m.account!.id,
      'qnb',
      reason: 'the specific name wins over the shared word',
    );
    // A message with only the shared word is a candidate, not an answer.
    final AccountMatch only = s.data.matchAccount('خصم من الأهلي');
    expect(only.weak || only.account?.id == 'other', isTrue);
    expect(only.weak, isTrue, reason: 'marked for review, not filed as certain');
  });

  test('the import list shows the account bank, not a registry name', () async {
    final MoneyStore s = await _store();
    final List<ImportCandidate> found = s.scanImport(<SmsMessage>[
      _msg('QNB Egypt', 'QNB Egypt: Purchase of EGP 70.00 at METRO on 20/12'),
    ]);
    expect(found, isNotEmpty);
    expect(found.first.accountId, 'qnb');
    expect(found.first.bankName, 'QNB');
    expect(found.first.bankName.toUpperCase(), isNot(contains('NATIONAL')));
  });
}

void _accountNameCases() {
  test('a message from another bank never renames his account', () async {
    final MoneyStore s = await _store();
    await s.ingestSms(<SmsMessage>[
      _msg('National Bank of Egypt', 'NBE: Purchase of EGP 40.00 at SHOP on 20/12'),
    ]);

    expect(
      s.data.accounts.single.name,
      'QNB',
      reason: 'an account is his, and a message does not rename it',
    );
    expect(s.data.entries.length, 1, reason: 'the row is still written');
    expect(
      s.data.entries.single.source,
      contains('review'),
      reason: 'and it is marked for his eye',
    );
  });

  test('editing the bank of an account changes its name and its mark', () async {
    final MoneyStore s = await _store();
    final Account before = s.data.accounts.single;
    await s.saveAccount(
      Account(
        id: before.id,
        name: 'QNB',
        kind: 'bank',
        currency: 'EGP',
        opening: before.opening,
        icon: 'assets/banks/qnb.png',
        keys: before.keys,
      ),
      namedByUser: true,
    );
    final Account after = s.data.accounts.single;
    expect(after.name, 'QNB');
    expect(after.icon, 'assets/banks/qnb.png');
    expect(s.bankIdOfAccount(after.id), 'qnb');
  });
}
