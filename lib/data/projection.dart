/// The model the screens read, built from ledger rows instead of the seven
/// document keys.
///
/// This is the seam the cache-and-sync work turns on: the document path builds
/// [MoneyData] from `money-tracker.*` JSON, and this builds the same shape from
/// rows. Both directions are here - a document can be turned into rows, and
/// rows into a model - so the two can be compared in a test rather than assumed
/// equal, and so a device holding an old document can seed the ledger with it
/// once.
///
/// Nothing is decided here that the model does not already decide: the paid
/// months of a bill come from `bill_periods`, a budget is a pair of category
/// and limit, and the month belongs to the screen, so it is passed in and never
/// read from a row.
library;

import 'coerce.dart' as coerce;
import 'ledger.dart';
import 'installment.dart';
import 'models.dart';
import 'row_map.dart';

/// The model, from the rows the ledger holds.
///
/// Rows the database has tombstoned are not here: [Ledger.visible] leaves them
/// out, so a deleted account or entry cannot come back through the projection.
MoneyData projectLedger(
  Ledger ledger, {
  required Settings settings,
  String month = '',
}) {
  final List<Category> categories = <Category>[
    for (final Row r in ledger.visible('categories')) categoryFromRow(r),
  ];
  final List<Account> accounts = <Account>[
    for (final Row r in ledger.visible('accounts')) accountFromRow(r),
  ];
  final List<Entry> entries = <Entry>[
    for (final Row r in ledger.visible('entries')) entryFromRow(r),
  ];

  // A bill's paid months are rows, not a column: one row per month, so a month
  // can be un-paid without touching the others. A skipped month is a row too,
  // and it is not a paid one.
  final Map<String, List<String>> paidMonths = <String, List<String>>{};
  for (final Row r in ledger.visible('bill_periods')) {
    if (!periodIsPaid(r)) continue;
    final String m = periodMonthOf(r);
    if (m.isEmpty) continue;
    final String billId = coerce.text(r['bill_id']);
    if (billId.isEmpty) continue;
    // A paid month with no transaction behind it is his own word - the mark
    // the Pay button writes, which no bank message will ever back. The suffix
    // has to survive the round trip: without it the mark came back from the
    // account as a bare month, the mirror read it as a stale flag from an older
    // build, and the next save un-paid a bill he had already paid. That is the
    // bill that flipped back to Upcoming on his phone.
    final bool hand = coerce.text(r['entry_id']).isEmpty;
    paidMonths.putIfAbsent(billId, () => <String>[]).add(hand ? '$m#hand' : m);
  }
  final List<Bill> bills = <Bill>[
    for (final Row r in ledger.visible('bills'))
      billFromRow(
        r,
        paidMonths: paidMonths[coerce.text(r['id'])] ?? const <String>[],
      ),
  ];

  // A plan's paid months are its payment rows: one row per period, the same
  // shape a bill uses, so paying and un-paying are one row either way.
  final Map<String, List<String>> paidPayments = <String, List<String>>{};
  for (final Row r in ledger.visible('installment_payments')) {
    if (!paymentPaid(r)) continue;
    final String m = paymentPeriodOf(r);
    if (m.isEmpty) continue;
    final String planId = coerce.text(r['installment_id']);
    if (planId.isEmpty) continue;
    paidPayments.putIfAbsent(planId, () => <String>[]).add(m);
  }
  final List<Installment> installments = <Installment>[
    for (final Row r in ledger.visible('installments'))
      installmentFromRow(
        r,
        paidMonths: paidPayments[coerce.text(r['id'])] ?? const <String>[],
      ),
  ];

  final List<Goal> goals = <Goal>[
    for (final Row r in ledger.visible('goals')) goalFromRow(r),
  ];

  final Map<String, double> budgets = <String, double>{
    for (final Row r in ledger.visible('budgets'))
      if (coerce.text(r['category_id']).isNotEmpty)
        coerce.text(r['category_id']): coerce.money(r['amount']),
  };

  return MoneyData(
    settings: settings,
    month: month,
    entries: entries,
    accounts: accounts,
    categories: categories,
    budgets: budgets,
    goals: goals,
    bills: bills,
    installments: installments,
  );
}

/// The rows a document's model becomes.
///
/// Used twice: once to seed the ledger from a device that already holds a
/// document, and once in the tests, to prove the two paths agree. A bill's paid
/// months travel as period rows, which is where the database keeps them.
Map<String, List<Row>> rowsOf(MoneyData d) => <String, List<Row>>{
  'accounts': <Row>[for (final Account a in d.accounts) accountRow(a)],
  'categories': <Row>[
    for (int i = 0; i < d.categories.length; i++)
      categoryRow(d.categories[i], sortOrder: i),
  ],
  'entries': <Row>[for (final Entry e in d.entries) entryRow(e)],
  'bills': <Row>[for (final Bill b in d.bills) billRow(b)],
  'bill_periods': <Row>[
    for (final Bill b in d.bills)
      for (final String m in b.paidMonths) periodRow(b.id, m),
  ],
  'goals': <Row>[for (final Goal g in d.goals) goalRow(g)],
  'budgets': <Row>[
    for (final MapEntry<String, double> e in d.budgets.entries)
      budgetRow(e.key, e.value),
  ],
  'profiles': <Row>[profileRow(d.settings)],
};

/// Put a document's model into a ledger, as rows with their identities.
void seedLedger(Ledger ledger, MoneyData d) {
  rowsOf(d).forEach((String table, List<Row> rows) {
    for (final Row r in rows) {
      ledger.put(table, r);
    }
  });
}
