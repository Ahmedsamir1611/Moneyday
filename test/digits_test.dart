import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/backup_doc.dart';
import 'package:moneyday/data/coerce.dart' as coerce;
import 'package:moneyday/data/format.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/screens/bills_screen.dart'
    show parseDateInput, prettyDate;

final RegExp _arabicDigit = RegExp('[٠-٩]');

MoneyData _ledger() => MoneyData(
  settings: Settings(lang: 'ar', monthStart: 25, currency: 'EGP'),
  accounts: <Account>[
    Account(
      id: 'a1',
      name: 'Cash',
      kind: 'cash',
      opening: 5000,
      currency: 'EGP',
    ),
  ],
  categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
  budgets: <String, double>{'food': 2000},
  goals: <Goal>[],
  bills: <Bill>[],
  entries: <Entry>[
    Entry(
      id: 'e1',
      date: '2026-12-19',
      amount: 12500,
      type: 'out',
      categoryId: 'food',
      accountId: 'a1',
      merchant: 'سوبر ماركت',
      time: '14:20',
    ),
  ],
);

void main() {
  tearDown(() => setNumeralsForLanguage('en'));

  test('figures follow the interface language', () {
    setNumeralsForLanguage('ar');
    expect(formatMoney(12500), '١٢,٥٠٠');
    expect(formatCount(43), '٤٣');
    expect(formatCount(12.5), '١٢.٥');
    expect(formatTime('14:20', ar: true), '٢:٢٠ م');
    expect(shortDate('2026-12-19', ar: true), '١٩ ديسمبر');
    setNumeralsForLanguage('en');
    expect(formatMoney(12500), '12,500');
    expect(formatCount(43), '43');
    expect(shortDate('2026-12-19', ar: false), '19 Dec');
  });

  test('an Arabic keyboard types figures the app can read', () {
    setNumeralsForLanguage('ar');
    // The amount fields strip commas and read either digit set.
    expect(double.tryParse(toLatinDigits('١٢٬٥٠٠').replaceAll(',', '')), 12500);
    expect(parseDueDay('٢٥'), 25);
    expect(parseDueDay('25'), 25);
    expect(parseDateInput('١٩ ديسمبر ٢٠٢٦'), '2026-12-19');
    expect(parseDateInput('19 Dec 2026'), '2026-12-19');
    expect(parseDateInput('2026-12-19'), '2026-12-19');
    expect(coerce.money('١٢٬٥٠٠'), 12500);
    expect(coerce.money('12,500'), 12500);
  });

  test('the pay sheet date reads back what it showed', () {
    setNumeralsForLanguage('ar');
    final String shown = prettyDate('2026-12-19', ar: true);
    expect(shown, '١٩ ديسمبر ٢٠٢٦');
    expect(parseDateInput(shown), '2026-12-19');
    setNumeralsForLanguage('en');
    final String shownEn = prettyDate('2026-12-19');
    expect(shownEn, '19 Dec 2026');
    expect(parseDateInput(shownEn), '2026-12-19');
  });

  test('what is stored and backed up stays Latin', () {
    setNumeralsForLanguage('ar');
    final String json = backupJson(_ledger());
    expect(
      _arabicDigit.hasMatch(json),
      isFalse,
      reason: 'Arabic digits leaked',
    );
    // The backup writes the Flutter document's own keys, with Latin figures.
    expect(json, contains('12500'));
    expect(json, contains('5000'));
    expect(json, contains('"monthStart": 25'));
    expect(json, contains('2026-12-19'));
    expect(json, contains('"tm": "14:20"'));
  });
}
