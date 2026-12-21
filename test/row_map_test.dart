/// Every model survives the trip to a row and back without losing a field.
///
/// The screens read the models and the database stores rows, so the mapping
/// between them is the one place a value can disappear quietly: a column name
/// spelled differently, an empty string that should have been null, a list that
/// arrives as a string. Each table is round-tripped here with every field set
/// to something that is not its default, so a field that is not mapped is a
/// field that comes back wrong.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/ids.dart';
import 'package:moneyday/data/row_map.dart';

void main() {
  test('an entry keeps every field, and its month comes from its date', () {
    final Entry e = Entry(
      id: 'e-1',
      date: '2026-12-18',
      amount: 88.5,
      type: 'xfer',
      categoryId: 'cat-1',
      accountId: 'acc-1',
      toAccountId: 'acc-2',
      merchant: 'Carrefour',
      description: 'weekly shop',
      month: 'ignored, recomputed',
      time: '16:05',
      tags: const <String>['food', 'weekly'],
      billId: 'bill-1',
      source: 'sms',
    );
    final Entry back = entryFromRow(entryRow(e));
    expect(back.id, uuidOf(e.id), reason: 'the row carries the server id');
    expect(back.date, e.date);
    expect(back.amount, e.amount);
    expect(back.type, e.type);
    expect(back.categoryId, uuidOf(e.categoryId));
    expect(back.accountId, uuidOf(e.accountId));
    expect(back.toAccountId, uuidOf(e.toAccountId));
    expect(back.merchant, e.merchant);
    expect(back.description, e.description);
    expect(back.time, e.time);
    expect(back.tags, e.tags);
    expect(back.billId, uuidOf(e.billId));
    expect(back.source, e.source);
    expect(
      back.month,
      '2026-12',
      reason: 'the month is computed, never stored',
    );
  });

  test(
    'an entry with nothing optional round-trips as absent, not as empty text',
    () {
      final Entry e = Entry(
        id: 'e-2',
        date: '2026-12-01',
        amount: 10,
        type: 'out',
        month: '2026-12',
      );
      final Map<String, dynamic> row = entryRow(e);
      expect(row['to_account_id'], isNull, reason: 'no transfer target');
      expect(row['category_id'], isNull);
      // account_id is NOT NULL on the table, so it travels as an empty string:
      // one null there refuses the whole row with 23502.
      expect(
        row['account_id'],
        isNull,
        reason: 'an entry with no account names none',
      );
      expect(row['bill_id'], isNull);
      // source is NOT NULL with '' as its default: a null here refused the
      // whole row with 23502 and nothing reached the account.
      expect(row['source'], '');
      expect(row['source'], isNotNull);
      expect(row['occurred_at'], isNull, reason: 'no time, not 00:00');
      final Entry back = entryFromRow(row);
      expect(back.toAccountId, '');
      expect(back.billId, '');
      expect(back.time, '');
      expect(back.tags, isEmpty);
    },
  );

  test('a transfer is the only kind that carries a second account', () {
    final Entry out = Entry(
      id: 'e-3',
      date: '2026-12-01',
      amount: 10,
      type: 'out',
      toAccountId: 'acc-2',
      month: '2026-12',
    );
    expect(
      entryRow(out)['to_account_id'],
      isNull,
      reason: 'the table refuses a second end on anything but a transfer',
    );
  });

  test('an account keeps every field', () {
    final Account a = Account(
      id: 'acc-1',
      name: 'CIB Visa',
      opening: 1200.5,
      kind: 'card',
      icon: 'visa',
      currency: 'EGP',
      limit: 25000,
      graceDays: 55,
      keys: const <String>['4412', 'cib visa'],
      pic: 'accounts/u-1/acc-1.webp',
    );
    final Account back = accountFromRow(accountRow(a));
    expect(back.id, uuidOf(a.id));
    expect(back.name, a.name);
    expect(back.opening, a.opening);
    expect(back.kind, a.kind);
    expect(back.icon, a.icon);
    expect(back.currency, a.currency);
    expect(back.limit, a.limit);
    expect(back.graceDays, a.graceDays);
    expect(back.keys, a.keys);
    expect(back.pic, a.pic);
  });

  test('a picture still on the phone is not written to the account', () {
    // A key on the device is not a path the account can read: sending it would
    // put a name in the row that no file answers to. The row goes up without a
    // picture and the path is patched in when the upload lands.
    final Account a = Account(
      id: 'acc-1',
      name: 'CIB Visa',
      pic: 'pabc123def456',
    );
    expect(accountRow(a).containsKey('picture_path'), isTrue);
    expect(accountRow(a)['picture_path'], isNull);
    final Category c = Category(id: 'cat-1', en: 'Food', ar: 'أكل', pic: 'pabc123');
    expect(categoryRow(c)['picture_path'], isNull);
  });

  test('a category keeps its parent, its two names and its picture', () {
    final Category c = Category(
      id: 'cat-1',
      en: 'Groceries',
      ar: 'بقالة',
      group: 'life',
      icon: 'cart',
      emoji: '🛒',
      pic: 'categories/u-1/cat-1.webp',
    );
    final Category back = categoryFromRow(
      categoryRow(c, sortOrder: 7, legacyId: 'groceries'),
    );
    expect(back.id, uuidOf(c.id));
    expect(back.en, c.en);
    expect(back.ar, c.ar);
    expect(back.group, uuidOf(c.group));
    expect(back.icon, c.icon);
    expect(back.emoji, c.emoji);
    expect(back.pic, c.pic);
    expect(
      categoryRow(c, sortOrder: 7, legacyId: 'groceries')['legacy_id'],
      'groceries',
    );
    expect(
      categoryRow(c)['legacy_id'],
      isNull,
      reason: 'a category he made has no legacy slug',
    );
  });

  test('a bill keeps every field except its paid months, which are rows', () {
    final Bill b = Bill(
      id: 'bill-1',
      name: 'Internet',
      amount: 450,
      sub: true,
      day: 21,
      paidMonths: const <String>['2026-11', '2026-12'],
      skippedMonth: '2026-10',
      paused: true,
      accountId: 'acc-1',
      categoryId: 'cat-1',
      startMonth: '2026-01',
      endMonth: '2026-12',
    );
    final Map<String, dynamic> row = billRow(b);
    expect(
      row.containsKey('paid_months'),
      isFalse,
      reason: 'a paid month is a bill_periods row, not a column',
    );
    final Bill back = billFromRow(row, paidMonths: const <String>['2026-11']);
    expect(back.id, uuidOf(b.id));
    expect(back.name, b.name);
    expect(back.amount, b.amount);
    expect(back.sub, b.sub);
    expect(back.day, b.day);
    expect(back.paused, b.paused);
    expect(back.accountId, uuidOf(b.accountId));
    expect(back.categoryId, uuidOf(b.categoryId));
    expect(back.startMonth, b.startMonth);
    expect(back.endMonth, b.endMonth);
    expect(back.paidMonths, <String>['2026-11']);
  });

  test('a bill month is a pair, and only a paid one counts as paid', () {
    final Map<String, dynamic> row = periodRow(
      'bill-1',
      '2026-12',
      entryId: 'e-1',
    );
    expect(row['bill_id'], uuidOf('bill-1'));
    expect(row['period'], '2026-12');
    expect(row['entry_id'], uuidOf('e-1'));
    expect(row.containsKey('id'), isFalse, reason: 'the pair is the identity');
    expect(periodMonthOf(row), '2026-12');
    expect(periodIsPaid(row), isTrue);
    expect(
      periodIsPaid(periodRow('bill-1', '2026-12', status: 'skipped')),
      isFalse,
    );
    expect(periodRow('bill-1', '2026-12')['entry_id'], isNull);
  });

  test('a goal and a budget keep their numbers', () {
    final Goal g = Goal(id: 'goal-1', name: 'Trip', saved: 3000, target: 9000);
    final Goal gb = goalFromRow(goalRow(g));
    expect(
      <String, dynamic>{
        'id': gb.id,
        'name': gb.name,
        'saved': gb.saved,
        'target': gb.target,
      },
      <String, dynamic>{
        'id': uuidOf(g.id),
        'name': g.name,
        'saved': g.saved,
        'target': g.target,
      },
    );
    final Map<String, dynamic> b = budgetRow('cat-1', 2500);
    expect(
      b['category_id'],
      uuidOf('cat-1'),
      reason: 'a budget names its category by the id the server knows',
    );
    expect(b['amount'], 2500);
    expect(
      b.containsKey('id'),
      isFalse,
      reason: 'the category is the identity',
    );
  });

  test('settings round-trip, and a column that is absent keeps what the device has', () {
    final Settings s = Settings(
      lang: 'ar',
      country: 'EG',
      currency: 'USD',
      theme: 'light',
      accent: 'mint',
      name: 'Ahmed',
      email: 'ahmed@example.com',
      emailVerified: true,
      monthStart: 25,
      avatar: 'avatar-key',
    );
    final Map<String, dynamic> row = profileRow(
      s,
      name: s.name,
      avatar: s.avatar,
      currencyChosen: true,
    );
    expect(row['display_name'], 'Ahmed');
    expect(row['month_start'], 25);
    expect(row['currency_chosen'], isTrue);
    expect(row.containsKey('user_id'), isFalse, reason: 'the database owns it');
    final Settings back = settingsFromProfile(row);
    expect(back.lang, s.lang);
    expect(back.country, s.country);
    expect(back.currency, s.currency);
    expect(back.theme, s.theme);
    expect(back.accent, s.accent);
    expect(back.name, s.name);
    // The account's address and its badge are the server's record of the
    // account, not a setting the app writes. A save never sends them, and a
    // read keeps whatever the device already had.
    expect(row.containsKey('email'), isFalse);
    expect(
      back.email,
      '',
      reason: 'the app does not write the account address',
    );
    expect(
      settingsFromProfile(row, fallback: s).email,
      s.email,
      reason: 'a read keeps the address the device already holds',
    );
    expect(
      row.containsKey('email_verified'),
      isFalse,
      reason: 'the server states it',
    );
    expect(back.emailVerified, isFalse);
    expect(
      settingsFromProfile(row, fallback: s).emailVerified,
      s.emailVerified,
    );
    expect(back.monthStart, s.monthStart);
    expect(back.avatar, s.avatar);
    expect(currencyChosenOf(row), isTrue);

    // A row written before a column existed: the device's value stands.
    final Settings kept = settingsFromProfile(<String, dynamic>{
      'lang': 'ar',
      'theme': 'light',
    }, fallback: s);
    expect(
      kept.currency,
      s.currency,
      reason: 'an absent column is not an empty setting',
    );
    expect(kept.monthStart, s.monthStart);
    expect(kept.name, s.name);
  });

  test('money arrives as a number or as text, and never as a wrong number', () {
    final Entry a = entryFromRow(<String, dynamic>{
      'id': 'e-4',
      'occurred_on': '2026-12-01',
      'amount': 250.75,
      'kind': 'out',
    });
    final Entry b = entryFromRow(<String, dynamic>{
      'id': 'e-5',
      'occurred_on': '2026-12-01',
      'amount': '250.750',
      'kind': 'out',
    });
    expect(a.amount, 250.75);
    expect(
      b.amount,
      250.75,
      reason: 'PostgREST may hand a numeric back as text',
    );
  });
}
