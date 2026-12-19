/// The web app's CSV, both ways: what it writes, what it reads, and that a file
/// can go across and come back without doubling anything.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/csv.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> freshStore() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  s.data.accounts.clear();
  s.data.entries.clear();
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the export is the web app\'s header and wording', () async {
    final MoneyStore s = await freshStore();
    s.data.accounts.add(Account(id: 'hsbc', name: 'HSBC', kind: 'bank', currency: 'EGP'));
    s.data.entries.add(Entry(
      id: '1',
      date: '2026-12-14',
      amount: 250.5,
      type: 'out',
      categoryId: 'groceries',
      accountId: 'hsbc',
      merchant: 'SPINNEYS',
      description: 'weekly, with a "note"',
      month: '2026-12',
      time: '19:40',
    ));
    final List<String> lines = s.exportCsv().split('\n');
    expect(lines.first, 'date,type,category,account,to_account,amount_egp,note,merchant,time,tags');
    expect(lines[1], '2026-12-14,expense,Groceries,HSBC,,250.50,"weekly, with a ""note""",SPINNEYS,19:40,');
  });

  test('its own file comes back as all already added', () async {
    final MoneyStore s = await freshStore();
    s.data.accounts.add(Account(id: 'hsbc', name: 'HSBC', kind: 'bank', currency: 'EGP'));
    s.data.entries.add(Entry(
      id: '1', date: '2026-12-14', amount: 250.5, type: 'out', categoryId: 'groceries',
      accountId: 'hsbc', merchant: 'SPINNEYS', description: '', month: '2026-12', time: '19:40',
    ));
    final CsvScan scan = scanCsv(s.exportCsv(), s.data);
    expect(scan.total, 1);
    expect(scan.ok, 0);
    expect(scan.dup, 1);
  });

  test('a file with one new row and one already here writes only the new one', () async {
    final MoneyStore s = await freshStore();
    s.data.accounts.add(Account(id: 'hsbc', name: 'HSBC', kind: 'bank', currency: 'EGP'));
    s.data.entries.add(Entry(
      id: '1', date: '2026-12-14', amount: 250.5, type: 'out', categoryId: 'groceries',
      accountId: 'hsbc', merchant: 'SPINNEYS', description: '', month: '2026-12', time: '19:40',
    ));
    const String file = 'date,type,category,account,to_account,amount_egp,note,merchant,time,tags\n'
        '2026-12-14,expense,Groceries,HSBC,,250.50,,SPINNEYS,19:40,\n'
        '2026-12-15,income,Salary,HSBC,,5000.00,,ACME,09:00,\n';
    final CsvScan scan = scanCsv(file, s.data);
    expect(scan.total, 2);
    expect(scan.dup, 1);
    expect(scan.ok, 1);
    expect(await s.commitCsv(scan), 1);
    expect(s.data.entries.length, 2);
    expect(s.data.entries.last.type, 'in');
    expect(s.data.entries.last.categoryId, 'salary');
  });

  test('an account that is not here yet is made, and named in the report', () async {
    final MoneyStore s = await freshStore();
    const String file = 'date,type,category,account,to_account,amount_egp,note,merchant,time,tags\n'
        '2026-12-15,expense,Other,Banque du Caire,,120.00,,UBER,10:00,\n';
    final CsvScan scan = scanCsv(file, s.data);
    expect(scan.newAccounts, <String>['Banque du Caire']);
    // The account is made, and the row is refused because a new account holds
    // nothing: no balance may go below zero, and an import is not an exception.
    // It is named as skipped rather than silently dropped.
    expect(await s.commitCsv(scan), 0);
    expect(s.lastImportSkipped, 1);
    expect(s.lastImportRefusals.single.needsOpening, isTrue);
    expect(s.data.accounts.single.name, 'Banque du Caire');
  });

  test('a row with no date or no money is an error, not a guess', () async {
    final MoneyStore s = await freshStore();
    const String file = 'date,type,category,account,to_account,amount_egp,note,merchant,time,tags\n'
        'not-a-date,expense,Groceries,HSBC,,10.00,,,,,\n'
        '2026-12-15,expense,Groceries,HSBC,,,note,,,\n';
    final CsvScan scan = scanCsv(file, s.data);
    expect(scan.ok, 0);
    expect(scan.errors, 2);
    expect(scan.rows[0].message, 'date');
    expect(scan.rows[1].message, 'amount');
  });
  _fileTests();
}

void _fileTests() {
  MoneyData blank() => MoneyData(
        settings: Settings(),
        entries: <Entry>[],
        accounts: <Account>[
          Account(
            id: 'a1',
            name: 'HSBC',
            kind: 'bank',
            currency: 'EGP',
            opening: 100000,
          ),
        ],
        categories: <Category>[Category(id: 'groceries', en: 'Groceries', ar: 'بقالة')],
        budgets: <String, double>{},
        goals: <Goal>[],
        bills: <Bill>[],
      );

  test('a file saved with a byte-order mark still reads', () {
    const String file = '\uFEFFdate,type,category,account,to_account,amount_egp,note,merchant,time,tags\n'
        '2026-12-14,expense,Groceries,HSBC,,250.50,,SPINNEYS,19:40,\n';
    final CsvScan scan = scanCsv(file, blank());
    expect(scan.fatal, isEmpty, reason: 'the header still matches with a mark in front of it');
    expect(scan.ok, 1);
  });

  test('a file with Arabic column names and Arabic type words reads', () {
    const String file = 'التاريخ,النوع,الفئة,الحساب,المبلغ\n'
        '2026-12-14,مصروف,بقالة,HSBC,250.50\n'
        '2026-12-15,دخل,بقالة,HSBC,5000\n';
    final CsvScan scan = scanCsv(file, blank());
    expect(scan.fatal, isEmpty);
    expect(scan.ok, 2);
    expect(scan.rows[0].type, 'out');
    expect(scan.rows[1].type, 'in');
  });
}
