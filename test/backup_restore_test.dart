/// The proof he asked for: export a real file, wipe the app's ledger, restore
/// from that file, and check that everything came back and nothing else moved.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/backup_doc.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _loaded() async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kSession: 'account',
    MoneyStore.kToken: 'token-for-tests',
  });
  final MoneyStore s = MoneyStore();
  await s.load();
  MoneyStore.pushOverride = () async => null;
  return s;
}

MoneyData _ledger() => MoneyData(
      settings: Settings(
        lang: 'ar',
        monthStart: 25,
        currency: 'EGP',
        name: 'أحمد',
        nameEn: 'Ahmed Samir',
      ),
      accounts: <Account>[
        Account(id: 'a1', name: 'Cash', kind: 'cash', opening: 5000, currency: 'EGP'),
        Account(
          id: 'a2',
          name: 'CIB Card',
          kind: 'card',
          opening: 0,
          currency: 'EGP',
          limit: 20000,
          graceDays: 55,
          keys: <String>['cib'],
        ),
        Account(id: 'a3', name: 'USD', kind: 'bank', opening: 100, currency: 'USD'),
      ],
      categories: <Category>[
        Category(id: 'food', en: 'Food', ar: 'الأكل'),
        Category(id: 'groc', en: 'Groceries', ar: 'بقالة', group: 'food'),
      ],
      budgets: <String, double>{'food': 2000, 'groc': 500},
      goals: <Goal>[Goal(id: 'g1', name: 'لابتوب', target: 30000, saved: 2000)],
      bills: <Bill>[
        Bill(id: 'b1', name: 'الإيجار', amount: 4500, day: 1, categoryId: 'food'),
      ],
      entries: <Entry>[
        Entry(
          id: 'e1',
          date: '2026-12-10',
          amount: 4500,
          type: 'out',
          categoryId: 'food',
          accountId: 'a1',
          merchant: 'سوبر ماركت',
          month: '2026-12',
          time: '14:20',
        ),
        Entry(
          id: 'e2',
          date: '2026-12-11',
          amount: 1000,
          type: 'xfer',
          categoryId: '',
          accountId: 'a1',
          toAccountId: 'a3',
          month: '2026-12',
        ),
      ],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => MoneyStore.pushOverride = null);

  test('export a real file, wipe, restore: everything comes back', () async {
    final MoneyStore store = await _loaded();
    store.data = _ledger();

    // 1. Export to a file on disk, exactly as the export button does.
    final File file = File('/tmp/moneyday-backup-real.json');
    await file.writeAsString(backupJson(store.data));
    expect(await file.length(), greaterThan(200));

    final Map<String, double?> balancesBefore = <String, double?>{
      for (final Account a in store.data.accounts)
        a.id: store.data.balanceOfAccount(a),
    };

    // 2. Wipe the ledger the way a fresh install would be empty.
    store.data.accounts.clear();
    store.data.entries.clear();
    store.data.categories.clear();
    store.data.budgets.clear();
    store.data.goals.clear();
    store.data.bills.clear();
    expect(store.data.entries, isEmpty);

    // 3. Restore from the file, read back from disk.
    final BackupRead read = readBackupJson(await file.readAsString());
    expect(read.ok, isTrue, reason: '${read.refusal?.reason}');
    await store.restoreBackup(read.data!);

    // 4. Everything is back, field by field.
    expect(store.data.accounts.length, 3);
    expect(store.data.entries.length, 2);
    expect(store.data.categories.length, 2);
    expect(store.data.budgets, <String, double>{'food': 2000, 'groc': 500});
    expect(store.data.goals.single.name, 'لابتوب');
    expect(store.data.bills.single.name, 'الإيجار');
    expect(store.data.settings.monthStart, 25);
    expect(store.data.settings.name, 'أحمد');
    // The English name travels too: the report prints the one the language
    // reads, and losing the other one would bring back a nameless page.
    expect(store.data.settings.nameEn, 'Ahmed Samir');

    // The card kept its limit and its grace days; the wallet kept its currency.
    final Account card = store.data.accounts.firstWhere((Account a) => a.id == 'a2');
    expect(card.limit, 20000);
    expect(card.graceDays, 55);
    expect(card.keys, contains('cib'));
    final Account usd = store.data.accounts.firstWhere((Account a) => a.id == 'a3');
    expect(usd.currency, 'USD');

    // The balances read the same as before the wipe, card debt included.
    for (final Account a in store.data.accounts) {
      expect(store.data.balanceOfAccount(a), balancesBefore[a.id],
          reason: 'balance of ${a.name}');
    }

    // Nothing else was touched: the session is still the same session.
    expect(store.session, 'account');
    expect(store.accountToken, 'token-for-tests');
  });

  test('a restore does not trip the no-negative-balance rule', () async {
    final MoneyStore store = await _loaded();
    // A backup of a ledger that is already short - which a restore must accept,
    // because it is the ledger as it was, not a movement into it.
    final MoneyData short_ = _ledger()
      ..accounts[0] = Account(id: 'a1', name: 'Cash', kind: 'cash', opening: 0, currency: 'EGP');
    final String text = backupJson(short_);
    final BackupRead read = readBackupJson(text);
    expect(read.ok, isTrue);
    await store.restoreBackup(read.data!);
    expect(store.data.accounts.first.opening, 0);
    expect(store.data.entries.length, 2);
  });
}
