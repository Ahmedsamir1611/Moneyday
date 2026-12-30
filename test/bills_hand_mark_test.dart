/// A bill he marked paid stays paid.
///
/// From his phone on 0.3.101: Rent was marked paid, QNB Loan flipped to
/// Upcoming on the same tap, both read Paid a moment later, and after a sync
/// Rent was back to Upcoming with "paid 1 of 2". The Pay button's mark is his
/// own word - no bank message will ever back it - and it has to survive both
/// the account and the mirror that runs on the next save.
library;

import 'package:flutter/material.dart' hide Row;
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/ledger.dart' as ld;
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/remote.dart';
import 'package:moneyday/data/sync_engine.dart';
import 'package:moneyday/data/projection.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements Remote {
  final Map<String, Map<String, ld.Row>> tables = <String, Map<String, ld.Row>>{};

  @override
  Future<List<ld.Row>> selectSince(String table, String sinceIso,
          {int limit = 500, String? sinceId}) async =>
      <ld.Row>[for (final ld.Row r in (tables[table] ?? <String, ld.Row>{}).values) r];

  @override
  Future<ld.Row?> selectOne(String table, ld.Row match) async =>
      (tables[table] ?? <String, ld.Row>{})['${match['id']}'];

  @override
  Future<ld.Row?> insert(String table, ld.Row row) async {
    final ld.Row stored = <String, dynamic>{...row, 'rev': 1};
    (tables[table] ??= <String, ld.Row>{})[ld.rowKey(table, row)] = stored;
    return stored;
  }

  @override
  Future<ld.Row?> update(String table, ld.Row match, ld.Row patch, int rev) async {
    final Map<String, ld.Row> t = tables[table] ??= <String, ld.Row>{};
    final String key = ld.rowKey(table, match);
    final ld.Row stored = <String, dynamic>{...?t[key], ...patch, 'rev': rev + 1};
    t[key] = stored;
    return stored;
  }

  @override
  Future<ld.Row?> upsert(String table, ld.Row row, String onConflict) async =>
      insert(table, row);
}

Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kSession: 'account',
    MoneyStore.kToken: 'token',
    MoneyStore.kEmail: 'ahmed@example.com',
  });
  final MoneyStore s = MoneyStore();
  await s.load();
  await s.enterDatabaseMode();
  MoneyStore.pushOverride = () async => null;
  MoneyStore.refreshOverride = () async => null;
  MoneyStore.readProfileOverride = () async => <String, dynamic>{
        'id': 'u1',
        'display_name': 'Ahmed',
      };
  s.engineFactory = (ld.Ledger l) => SyncEngine(ledger: l, remote: _Server());
  await s.connectAccount();
  s.data = MoneyData(
    settings: Settings(lang: 'en', currency: 'EGP', monthStart: 25),
    accounts: <Account>[
      Account(id: 'qnb', name: 'QNB', kind: 'bank', currency: 'EGP', opening: 20000),
    ],
    categories: <Category>[Category(id: 'home', en: 'Home', ar: 'البيت')],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[
      Bill(id: 'rent', name: 'Rent', amount: 3000, day: 1, categoryId: 'home', accountId: 'qnb'),
      Bill(id: 'loan', name: 'QNB Loan', amount: 1280.03, day: 20, categoryId: 'home', accountId: 'qnb'),
    ],
    entries: <Entry>[
      // The loan was really paid in this cycle, by a transaction.
      Entry(
        id: 'e1',
        date: '2026-12-28',
        amount: 1280.03,
        type: 'out',
        categoryId: 'home',
        accountId: 'qnb',
        merchant: 'QNB Loan',
        month: '2026-12',
        billId: 'loan',
      ),
    ],
    month: '2026-12',
  );
  // The two bills and the loan's payment reach the account the way they do in
  // the app: through the store's own save path, so the projection can read
  // them back.
  final List<Bill> bills = <Bill>[...s.data.bills];
  final List<Entry> entries = <Entry>[...s.data.entries];
  s.data.bills = <Bill>[];
  s.data.entries = <Entry>[];
  for (final Bill b in bills) {
    await s.upsertBill(b);
  }
  for (final Entry e in entries) {
    await s.upsertEntry(e);
  }
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() {
    MoneyStore.pushOverride = null;
    MoneyStore.refreshOverride = null;
  });

  test('the Pay mark comes back from the account as his own word', () async {
    final MoneyStore s = await _store();
    await s.markBillPaid(s.data.bills.firstWhere((Bill b) => b.name == 'Rent'), '2026-12');

    final MoneyData back = projectLedger(
      s.engine!.ledger,
      settings: s.data.settings,
    );
    final Bill rent = back.bills.firstWhere((Bill b) => b.name == 'Rent');
    expect(
      rent.paidMonths,
      contains('2026-12#hand'),
      reason: 'the mark survives the round trip as a mark, not a bare month',
    );
  });

  test('marking one bill paid does not un-pay the other', () async {
    final MoneyStore s = await _store();
    // What a pull leaves on the phone: bills rebuilt from the account's rows.
    final MoneyData pulled = projectLedger(
      s.engine!.ledger,
      settings: s.data.settings,
    );
    s.data = pulled;

    expect(s.isBillPaid(s.data.bills.firstWhere((Bill b) => b.name == 'QNB Loan'), '2026-12'), isTrue);

    await s.markBillPaid(s.data.bills.firstWhere((Bill b) => b.name == 'Rent'), '2026-12');

    expect(s.isBillPaid(s.data.bills.firstWhere((Bill b) => b.name == 'Rent'), '2026-12'), isTrue);
    expect(
      s.isBillPaid(s.data.bills.firstWhere((Bill b) => b.name == 'QNB Loan'), '2026-12'),
      isTrue,
      reason: 'the loan was paid by a transaction and stays paid',
    );
  });

  test('and the mark is still there after the next sync', () async {
    final MoneyStore s = await _store();
    await s.markBillPaid(s.data.bills.firstWhere((Bill b) => b.name == 'Rent'), '2026-12');
    await s.afterSave;

    // The pull that reverted it on his phone.
    final MoneyData pulled = projectLedger(
      s.engine!.ledger,
      settings: s.data.settings,
    );
    s.data = pulled;

    // Then any save, which is what runs the mirror.
    await s.markBillPaid(s.data.bills.firstWhere((Bill b) => b.name == 'QNB Loan'), '2026-12');

    expect(
      s.isBillPaid(s.data.bills.firstWhere((Bill b) => b.name == 'Rent'), '2026-12'),
      isTrue,
      reason: 'paid stays paid across a sync and a save',
    );
    expect(
      projectLedger(s.engine!.ledger, settings: s.data.settings)
          .bills
          .firstWhere((Bill b) => b.name == 'Rent')
          .paidMonths,
      contains('2026-12#hand'),
    );
  });
}
