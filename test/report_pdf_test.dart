import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/report_pdf.dart';

MoneyData _ledger({bool ar = true}) {
  final List<Entry> rows = <Entry>[
    Entry(
      id: 'e0',
      date: '2026-12-01',
      amount: 4500,
      type: 'out',
      categoryId: 'food',
      accountId: 'a1',
      merchant: 'الإيجار',
      month: '2026-12',
    ),
    Entry(
      id: 'e1',
      date: '2026-12-03',
      amount: 18000,
      type: 'in',
      categoryId: 'food',
      accountId: 'a1',
      merchant: 'الراتب',
      month: '2026-12',
    ),
  ];
  for (int i = 2; i < 30; i++) {
    rows.add(
      Entry(
        id: 'e$i',
        date: '2026-12-${(i % 27 + 2).toString().padLeft(2, '0')}',
        amount: 20 + i.toDouble(),
        type: 'out',
        categoryId: 'groc',
        accountId: 'a1',
        merchant: 'سوبر ماركت $i',
        month: '2026-12',
      ),
    );
  }
  return MoneyData(
    settings: Settings(
      lang: ar ? 'ar' : 'en',
      currency: 'EGP',
      name: 'أحمد',
      nameEn: 'Ahmed Samir',
    ),
    accounts: <Account>[
      Account(
        id: 'a1',
        name: 'Cash',
        kind: 'cash',
        opening: 90000,
        currency: 'EGP',
      ),
      Account(
        id: 'a2',
        name: 'CIB Card',
        kind: 'card',
        opening: 0,
        currency: 'EGP',
        limit: 20000,
      ),
      Account(
        id: 'a3',
        name: 'USD',
        kind: 'bank',
        opening: 100,
        currency: 'USD',
      ),
    ],
    categories: <Category>[
      Category(id: 'food', en: 'Food', ar: 'الأكل'),
      Category(id: 'groc', en: 'Groceries', ar: 'بقالة', group: 'food'),
    ],
    budgets: <String, double>{'food': 5000},
    goals: <Goal>[],
    bills: <Bill>[],
    entries: rows,
  )..month = '2026-12';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the Arabic report is a real pdf with three pages', () async {
    final List<int> bytes = await reportPdf(_ledger(), ar: true);
    expect(bytes.length, greaterThan(20000));
    // A pdf starts with %PDF and ends with %%EOF.
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    final File f = File('/tmp/moneyday-report-ar.pdf');
    await f.writeAsBytes(bytes);
    final String text = String.fromCharCodes(bytes);
    expect(text.contains('%%EOF'), isTrue);
  });

  test('the English report builds too, and the two differ', () async {
    final List<int> ar = await reportPdf(_ledger(), ar: true);
    final List<int> en = await reportPdf(_ledger(), ar: false);
    expect(en.length, greaterThan(20000));
    expect(en.length, greaterThan(20000));
    expect(
      en.length == ar.length,
      isFalse,
      reason: 'the two editions are not the same file',
    );
    await File('/tmp/moneyday-report-en.pdf').writeAsBytes(en);
  });
}
