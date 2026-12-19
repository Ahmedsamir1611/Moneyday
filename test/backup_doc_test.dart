import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/backup_doc.dart';
import 'package:moneyday/data/models.dart';

MoneyData _ledger() => MoneyData(
      settings: Settings(lang: 'ar', monthStart: 25, currency: 'EGP'),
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
  test('a backup carries the whole ledger and says what wrote it', () {
    final Map<String, dynamic> doc = backupDoc(_ledger());
    expect(doc['format'], kBackupFormat);
    expect(doc['version'], kBackupVersion);
    expect(doc['written_by'], isNotEmpty);
    expect((doc['accounts'] as List).length, 3);
    expect((doc['entries'] as List).length, 2);
    expect((doc['categories'] as List).length, 2);
    expect((doc['goals'] as List).length, 1);
    expect((doc['bills'] as List).length, 1);
    expect(doc['budgets'], <String, double>{'food': 2000, 'groc': 500});
  });

  test('export, wipe, import gives back the same ledger', () {
    final MoneyData before = _ledger();
    final String text = backupJson(before);
    final BackupRead read = readBackupJson(text);
    expect(read.ok, isTrue, reason: '${read.refusal?.reason}');
    final MoneyData after = read.data!;

    expect(jsonEncode(backupDoc(after)['settings']), jsonEncode(backupDoc(before)['settings']));
    expect(jsonEncode(backupDoc(after)['accounts']), jsonEncode(backupDoc(before)['accounts']));
    expect(jsonEncode(backupDoc(after)['entries']), jsonEncode(backupDoc(before)['entries']));
    expect(jsonEncode(backupDoc(after)['categories']), jsonEncode(backupDoc(before)['categories']));
    expect(jsonEncode(backupDoc(after)['goals']), jsonEncode(backupDoc(before)['goals']));
    expect(jsonEncode(backupDoc(after)['bills']), jsonEncode(backupDoc(before)['bills']));
    expect(backupDoc(after)['budgets'], backupDoc(before)['budgets']);

    // The balances read the same, including the card's debt and the two
    // currencies living side by side without a rate.
    for (final Account a in before.accounts) {
      expect(
        after.balanceOfAccount(after.accounts.firstWhere((Account x) => x.id == a.id)),
        before.balanceOfAccount(a),
      );
    }
  });

  test('a file from a newer app is refused, not half-restored', () {
    final Map<String, dynamic> doc = backupDoc(_ledger());
    doc['version'] = kBackupVersion + 1;
    doc['written_by'] = '0.9.0+900';
    final BackupRead read = readBackupJson(jsonEncode(doc));
    expect(read.ok, isFalse);
    expect(read.refusal!.reason, 'newer');
    expect(read.writtenBy, '0.9.0+900');
    expect(read.data, isNull);
  });

  test('a stray json file is not a backup', () {
    expect(readBackupJson('{"hello":"world"}').refusal!.reason, 'not-a-backup');
    expect(readBackupJson('not json at all').refusal!.reason, 'not-a-backup');
    expect(readBackupJson('[1,2,3]').refusal!.reason, 'not-a-backup');
  });

  test('a damaged backup is refused rather than half-loaded', () {
    final Map<String, dynamic> doc = backupDoc(_ledger());
    doc.remove('accounts');
    expect(readBackupJson(jsonEncode(doc)).refusal!.reason, 'broken');
  });
}
