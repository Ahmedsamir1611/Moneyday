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
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/projection.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  MoneyStore.pushOverride = () async => null;
  MoneyStore.refreshOverride = () async => null;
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
    await s.markBillPaid(s.data.bills.firstWhere((Bill b) => b.id == 'rent'), '2026-12');

    final MoneyData back = projectLedger(
      s.engine!.ledger,
      settings: s.data.settings,
    );
    final Bill rent = back.bills.firstWhere((Bill b) => b.id == 'rent');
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
    s.data.bills = pulled.bills;

    expect(s.isBillPaid(s.data.bills.firstWhere((Bill b) => b.id == 'loan'), '2026-12'), isTrue);

    await s.markBillPaid(s.data.bills.firstWhere((Bill b) => b.id == 'rent'), '2026-12');

    expect(s.isBillPaid(s.data.bills.firstWhere((Bill b) => b.id == 'rent'), '2026-12'), isTrue);
    expect(
      s.isBillPaid(s.data.bills.firstWhere((Bill b) => b.id == 'loan'), '2026-12'),
      isTrue,
      reason: 'the loan was paid by a transaction and stays paid',
    );
  });

  test('and the mark is still there after the next sync', () async {
    final MoneyStore s = await _store();
    await s.markBillPaid(s.data.bills.firstWhere((Bill b) => b.id == 'rent'), '2026-12');
    await s.afterSave;

    // The pull that reverted it on his phone.
    final MoneyData pulled = projectLedger(
      s.engine!.ledger,
      settings: s.data.settings,
    );
    s.data.bills = pulled.bills;

    // Then any save, which is what runs the mirror.
    await s.markBillPaid(s.data.bills.firstWhere((Bill b) => b.id == 'loan'), '2026-12');

    expect(
      s.isBillPaid(s.data.bills.firstWhere((Bill b) => b.id == 'rent'), '2026-12'),
      isTrue,
      reason: 'paid stays paid across a sync and a save',
    );
    expect(
      projectLedger(s.engine!.ledger, settings: s.data.settings)
          .bills
          .firstWhere((Bill b) => b.id == 'rent')
          .paidMonths,
      contains('2026-12#hand'),
    );
  });
}
