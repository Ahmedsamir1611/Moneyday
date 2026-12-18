/// Defect 22: the search box missed entries by the name printed on them.
///
/// The list printed "Transfer" and "Card repayment", and a row whose category
/// is stored in Arabic only printed the Arabic name; the filter looked at
/// category names, the merchant, the note, the month, the time, the tags and
/// the account, so those printed words could not be found while they were on
/// screen. The title now comes from one function that the row and the search
/// both use.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/entry_search.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/i18n/strings.dart';

MoneyData data({List<Account>? accounts, List<Category>? categories}) =>
    MoneyData(
      settings: Settings(),
      entries: <Entry>[],
      accounts:
          accounts ??
          <Account>[
            Account(id: 'a1', name: 'CIB', opening: 0),
            Account(id: 'card1', name: 'Credit card', kind: 'card', limit: 5000),
          ],
      categories:
          categories ??
          <Category>[
            Category(id: 'groceries', en: 'Groceries', ar: 'بقالة', group: 'food'),
            Category(id: 'food', en: 'Food', ar: 'الأكل'),
            Category(
              id: 'taxi',
              en: 'Taxi and ride-hailing',
              ar: 'تاكسي وأوبر',
              group: 'transport',
            ),
            Category(id: 'transport', en: 'Transport', ar: 'المواصلات'),
          ],
      budgets: <String, double>{},
      goals: <Goal>[],
      bills: <Bill>[],
    );

Entry entry({
  String type = 'out',
  String categoryId = '',
  String merchant = '',
  String description = '',
  String toAccountId = '',
}) => Entry(
  id: '1',
  date: '20261218',
  amount: 120,
  type: type,
  categoryId: categoryId,
  accountId: 'a1',
  toAccountId: toAccountId,
  merchant: merchant,
  description: description,
  month: '2026-12',
  time: '19:40',
);

bool finds(MoneyData d, Entry e, String query, {String account = ''}) =>
    entrySearchText(d, e, accountName: account).contains(
      query.trim().toLowerCase(),
    );

void main() {
  test('a row titled Transfer is found by "transfer"', () {
    final MoneyData d = data();
    final Entry e = entry(type: 'xfer', toAccountId: 'a1');
    // The list prints "Transfer" on this row; it is not a category name.
    expect(entryRowTitle(d, e, const MoneyStrings('en')), 'Transfer');
    expect(finds(d, e, 'transfer'), isTrue);
    expect(
      finds(d, e, 'تحويل'),
      isTrue,
      reason: 'the Arabic title is searched too, whichever language is on',
    );
  });

  test('a repayment onto a card is found by "repayment"', () {
    final MoneyData d = data();
    final Entry e = entry(type: 'xfer', toAccountId: 'card1');
    final String title = entryRowTitle(d, e, const MoneyStrings('en'));
    expect(title.toLowerCase(), contains('repayment'));
    expect(finds(d, e, title), isTrue, reason: 'the printed title is searchable');
  });

  test('the printed category name is searchable in both languages', () {
    final MoneyData d = data();
    final Entry e = entry(categoryId: 'taxi');
    expect(
      entryRowTitle(d, e, const MoneyStrings('en')),
      'Taxi and ride-hailing',
    );
    expect(finds(d, e, 'taxi'), isTrue);
    expect(finds(d, e, 'ride'), isTrue);
    expect(finds(d, e, 'تاكسي'), isTrue);
    expect(finds(d, e, 'transp'), isTrue, reason: 'its parent category too');
  });

  test('a category stored in Arabic only is still found by that name', () {
    final MoneyData d = data(
      categories: <Category>[
        Category(id: 'other', en: '', ar: 'مصاريف متنوعة'),
      ],
    );
    final Entry e = entry(categoryId: 'other');
    expect(finds(d, e, 'مصاريف'), isTrue);
    expect(finds(d, e, 'متنوعة'), isTrue);
  });

  test('the merchant, the note, the time and the account still match', () {
    final MoneyData d = data();
    final Entry e = entry(
      categoryId: 'groceries',
      merchant: 'Carrefour',
      description: 'weekly shop',
    );
    expect(finds(d, e, 'carrefour'), isTrue);
    expect(finds(d, e, 'weekly'), isTrue);
    expect(finds(d, e, '19:40'), isTrue);
    expect(finds(d, e, 'CIB', account: 'CIB'), isTrue);
    expect(finds(d, e, 'nothing here'), isFalse);
  });

  test('an entry with no category at all falls back to its merchant', () {
    final MoneyData d = data();
    final Entry e = entry(merchant: 'Talabat');
    expect(entryRowTitle(d, e, const MoneyStrings('en')), 'Talabat');
    expect(finds(d, e, 'talabat'), isTrue);
  });
}
