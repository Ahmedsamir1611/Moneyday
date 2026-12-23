/// The model built from rows and the model built from the document are the same
/// model.
///
/// This is the seam the cache-and-sync work turns on. Until now the only way to
/// get a MoneyData was to decode the seven document keys; the ledger path is
/// the one the cache and the sync will use. If the two disagree, a device that
/// upgraded from a document would show different numbers than one that pulled,
/// which is the worst kind of bug to find in the field.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/ids.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/local_cache.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/projection.dart';
import 'package:shared_preferences/shared_preferences.dart';

MoneyData _doc() => MoneyData(
  settings: Settings(currency: 'EGP', monthStart: 25, lang: 'ar'),
  month: '2026-12',
  accounts: <Account>[
    Account(id: 'egp', name: 'CIB', opening: 66634.50, currency: 'EGP'),
    Account(id: 'usd', name: 'USD Wallet', opening: 900, currency: 'USD'),
  ],
  categories: <Category>[
    Category(id: 'food', en: 'Food', ar: 'الأكل'),
    Category(id: 'groceries', en: 'Groceries', ar: 'بقالة', group: 'food'),
  ],
  budgets: <String, double>{'groceries': 3000},
  goals: <Goal>[Goal(id: 'g1', name: 'Laptop', saved: 12000, target: 28000)],
  bills: <Bill>[
    Bill(
      id: 'b1',
      name: 'Internet',
      amount: 450,
      day: 18,
      sub: true,
      accountId: 'egp',
      paidMonths: <String>['2026-11', '2026-12'],
    ),
    Bill(id: 'b2', name: 'iCloud', amount: 60, day: 20, accountId: 'usd'),
  ],
  entries: <Entry>[
    Entry(
      id: 'e1',
      date: '2026-12-05',
      amount: 400,
      type: 'out',
      categoryId: 'groceries',
      accountId: 'egp',
      merchant: 'Seif',
      month: '2026-12',
    ),
    Entry(
      id: 'e2',
      date: '2026-12-06',
      amount: 60,
      type: 'out',
      categoryId: 'groceries',
      accountId: 'usd',
      merchant: 'iHerb',
      month: '2026-12',
    ),
    Entry(
      id: 'e3',
      date: '2026-12-13',
      amount: 1500,
      type: 'xfer',
      accountId: 'egp',
      toAccountId: 'usd',
      month: '2026-12',
    ),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('rows carry the document, and the document comes back', () {
    final MoneyData before = _doc();
    final Ledger ledger = Ledger();
    seedLedger(ledger, before);
    final MoneyData after = projectLedger(
      ledger,
      settings: before.settings,
      month: before.month,
    );

    expect(after.entries.length, before.entries.length);
    expect(
      after.entries.map((Entry e) => e.id).toList(),
      before.entries.map((Entry e) => uuidOf(e.id)).toList(),
    );
    expect(after.entries.first.amount, 400);
    expect(after.entries.last.toAccountId, uuidOf('usd'));
    expect(after.accounts.map((Account a) => a.currency).toList(), <String>[
      'EGP',
      'USD',
    ]);
    expect(after.budgets, <String, double>{uuidOf('groceries'): 3000});
    expect(after.goals.single.target, 28000);
    // A bill's paid months are rows, and they come back as months.
    final Bill internet = after.bills.firstWhere(
      (Bill b) => b.id == uuidOf('b1'),
    );
    expect(internet.paidMonths, <String>['2026-11', '2026-12']);
    expect(internet.amount, 450);
    expect(
      after.bills.firstWhere((Bill b) => b.id == uuidOf('b2')).paidMonths,
      isEmpty,
    );
  });

  test('the projection agrees with the document on the figures', () {
    // The same rows, two ways of reading them: the projection must not invent a
    // different total, which is what a broken upgrade would look like.
    final MoneyData before = _doc();
    final Ledger ledger = Ledger();
    seedLedger(ledger, before);
    final MoneyData after = projectLedger(
      ledger,
      settings: before.settings,
      month: before.month,
    );
    expect(after.totalBalance, before.totalBalance);
    expect(after.monthEntries.length, before.monthEntries.length);
    expect(after.budgetTotal, before.budgetTotal);
    expect(after.budgetSpent, before.budgetSpent);
  });

  test('a deleted row does not come back through the projection', () {
    final MoneyData before = _doc();
    final Ledger ledger = Ledger();
    seedLedger(ledger, before);
    ledger.rememberTombstone('entries', uuidOf('e1'), 2);
    final MoneyData after = projectLedger(
      ledger,
      settings: before.settings,
      month: before.month,
    );
    expect(after.entries.any((Entry e) => e.id == uuidOf('e1')), isFalse);
  });

  test('the cache holds the ledger and reads it back', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final Ledger ledger = Ledger();
    seedLedger(ledger, _doc());

    await LocalCache.save(prefs, ledger);
    final Ledger back = (await LocalCache.load(prefs)).ledger;

    expect(back.visible('entries').length, 3);
    expect(back.visible('accounts').length, 2);
    expect(back.visible('bill_periods').length, 2);
    expect(back.visible('budgets').length, 1);
    final MoneyData projected = projectLedger(
      back,
      settings: _doc().settings,
      month: '2026-12',
    );
    expect(projected.entries.length, 3);
    expect(
      projected.bills
          .firstWhere((Bill b) => b.id == uuidOf('b1'))
          .paidMonths
          .length,
      2,
    );
  });

  test('a cache written under another schema is discarded', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'moneyday.v2.schema': 1,
      'moneyday.v2.entries': '[{"id":"e1","amount":10}]',
    });
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect((await LocalCache.load(prefs)).ledger.visible('entries'), isEmpty);
  });

  test('the upgrade deletes the document keys once', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'money-tracker.entries.v1': '[]',
      'money-tracker.settings.v1': '{}',
      'money-tracker.demo.v1': '{"seed":true}',
      'something-else': 'kept',
    });
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(LocalCache.upgraded(prefs), isFalse);
    final int removed = await LocalCache.upgradeFromDocument(prefs);
    expect(removed, 3);
    expect(prefs.getString('money-tracker.entries.v1'), isNull);
    expect(prefs.getString('something-else'), 'kept');
    expect(LocalCache.upgraded(prefs), isTrue);
    // Once only: a second call must not touch anything, whatever has been
    // written since.
    await prefs.setString('money-tracker.entries.v1', '[]');
    expect(await LocalCache.upgradeFromDocument(prefs), 0);
    expect(prefs.getString('money-tracker.entries.v1'), '[]');
  });
}
