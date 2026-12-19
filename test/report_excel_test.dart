import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/report_excel.dart';

MoneyData _ledger() => MoneyData(
      settings: Settings(lang: 'ar'),
      accounts: <Account>[
        Account(id: 'a1', name: 'Cash', kind: 'cash', opening: 5000, currency: 'EGP'),
        Account(
          id: 'a2',
          name: 'CIB Card',
          kind: 'card',
          opening: 0,
          currency: 'EGP',
          limit: 20000,
        ),
      ],
      categories: <Category>[
        Category(id: 'food', en: 'Food', ar: 'الأكل'),
        Category(id: 'groc', en: 'Groceries', ar: 'بقالة', group: 'food'),
      ],
      budgets: <String, double>{'food': 1000},
      goals: <Goal>[],
      bills: <Bill>[
        Bill(id: 'b1', name: 'الإيجار', amount: 4500, day: 1, categoryId: 'food'),
      ],
      entries: <Entry>[
        Entry(
          id: 'e1',
          date: '2026-12-10',
          amount: 200,
          type: 'out',
          categoryId: 'groc',
          accountId: 'a1',
          merchant: 'سوبر ماركت',
          month: '2026-12',
        ),
        Entry(
          id: 'e2',
          date: '2026-12-11',
          amount: 18000,
          type: 'in',
          categoryId: 'food',
          accountId: 'a1',
          month: '2026-12',
        ),
      ],
    )..month = '2026-12';

void main() {
  test('the workbook is a zip with the six sheets he approved', () {
    final List<int> bytes = reportWorkbook(_ledger(), ar: true);
    expect(bytes, isNotEmpty);
    final Archive a = ZipDecoder().decodeBytes(bytes);
    final List<String> names = a.files.map((ArchiveFile f) => f.name).toList();
    expect(names, contains('[Content_Types].xml'));
    expect(names, contains('xl/workbook.xml'));
    expect(names, contains('xl/styles.xml'));
    for (int i = 1; i <= 6; i++) {
      expect(names, contains('xl/worksheets/sheet$i.xml'));
    }

    final String workbook = utf8.decode(
      a.files.firstWhere((ArchiveFile f) => f.name == 'xl/workbook.xml').content,
    );
    for (final String sheet in <String>[
      'الحركات',
      'الملخص',
      'الحسابات',
      'التصنيفات',
      'الميزانيات',
      'الفواتير',
    ]) {
      expect(workbook, contains(sheet), reason: 'sheet named $sheet');
    }
  });

  test('the figures are the app figures, and they are numbers not text', () {
    final MoneyData d = _ledger();
    final Archive a = ZipDecoder().decodeBytes(reportWorkbook(d));
    final String summary = utf8.decode(
      a.files
          .firstWhere((ArchiveFile f) => f.name == 'xl/worksheets/sheet2.xml')
          .content,
    );
    // Income 18000 and spending 200 come from the model's own getters.
    expect(summary, contains('<v>${d.income}</v>'));
    expect(summary, contains('<v>${d.spent}</v>'));
    expect(summary, contains('<v>${d.income - d.spent}</v>'));

    final String budgets = utf8.decode(
      a.files
          .firstWhere((ArchiveFile f) => f.name == 'xl/worksheets/sheet5.xml')
          .content,
    );
    expect(budgets, contains('<v>${d.spentUnder('food')}</v>'));
  });

  test('every part is well-formed enough to open: no unescaped text', () {
    final Archive a = ZipDecoder().decodeBytes(reportWorkbook(_ledger()));
    for (final ArchiveFile f in a.files) {
      if (!f.name.endsWith('.xml') && !f.name.endsWith('.rels')) continue;
      final String text = utf8.decode(f.content);
      expect(text.startsWith('<?xml'), isTrue, reason: f.name);
      // A bare ampersand is the classic reason Excel refuses a file.
      expect(RegExp(r'&(?!amp;|lt;|gt;|quot;|apos;|#)').hasMatch(text), isFalse,
          reason: f.name);
    }
  });

  test('a merchant with an ampersand and a quote does not break the file', () {
    final MoneyData d = _ledger();
    d.entries[0] = Entry(
      id: 'e1',
      date: '2026-12-10',
      amount: 200,
      type: 'out',
      categoryId: 'groc',
      accountId: 'a1',
      merchant: 'A & B "shop"',
      month: '2026-12',
    );
    final Archive a = ZipDecoder().decodeBytes(reportWorkbook(d));
    final String sheet = utf8.decode(
      a.files
          .firstWhere((ArchiveFile f) => f.name == 'xl/worksheets/sheet1.xml')
          .content,
    );
    expect(sheet, contains('A &amp; B &quot;shop&quot;'));
  });

  test('the file really is a file: it lands on disk and reads back', () async {
    final List<int> bytes = reportWorkbook(_ledger());
    final File f = File('/tmp/moneyday-report-test.xlsx');
    await f.writeAsBytes(bytes);
    expect(await f.length(), bytes.length);
    final Archive back = ZipDecoder().decodeBytes(await f.readAsBytes());
    expect(back.files.length, greaterThanOrEqualTo(10));
  });
}
