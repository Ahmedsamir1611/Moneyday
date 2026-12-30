/// A plan's rows: saved, paid, un-paid and deleted, and what the model reads
/// back from the ledger afterwards.
library;

import 'package:flutter/material.dart' hide Row;
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/installment.dart';
import 'package:moneyday/data/ledger.dart' as ld;
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/projection.dart';
import 'package:moneyday/data/remote.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync_engine.dart';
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

Future<MoneyStore> _signedIn(_Server server) async {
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
  s.engineFactory = (ld.Ledger l) => SyncEngine(ledger: l, remote: server);
  await s.connectAccount();
  await s.saveAccount(
    Account(id: 'a1', name: 'HSBC', currency: 'EGP', kind: 'bank', opening: 50000),
  );
  return s;
}

Installment _plan({int count = 12}) => Installment(
      id: 'plan1',
      name: 'Laptop',
      total: 36000,
      count: count,
      firstMonth: '2027-01',
      dueDay: 5,
      accountId: 'a1',
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    MoneyStore.pushOverride = null;
    MoneyStore.refreshOverride = null;
    MoneyStore.readProfileOverride = null;
  });

  test('a saved plan writes one payment row per period, and reads back', () async {
    final MoneyStore s = await _signedIn(_Server());
    expect(await s.saveInstallment(_plan()), isTrue);
    await s.afterSave;

    expect(s.data.installments, hasLength(1));
    expect(s.data.installments.single.schedule, hasLength(12));

    final MoneyData back = projectLedger(s.engine!.ledger, settings: s.data.settings);
    expect(back.installments, hasLength(1));
    expect(back.installments.single.name, 'Laptop');
    expect(back.installments.single.total, 36000);
    expect(back.installments.single.count, 12);
    expect(back.installments.single.paidCount, 0);
    expect(back.installments.single.schedule.first.amount, 3000);
  });

  test('paying a month marks it, and paying it twice is one payment', () async {
    final MoneyStore s = await _signedIn(_Server());
    await s.saveInstallment(_plan());
    await s.afterSave;

    await s.payInstallment(s.data.installments.single, '2027-01');
    await s.payInstallment(s.data.installments.single, '2027-01');
    await s.afterSave;

    final MoneyData back = projectLedger(s.engine!.ledger, settings: s.data.settings);
    expect(back.installments.single.paidMonths, <String>['2027-01']);
    expect(back.installments.single.paidCount, 1);
    expect(back.installments.single.remaining, 33000);
  });

  test('un-paying gives the month back', () async {
    final MoneyStore s = await _signedIn(_Server());
    await s.saveInstallment(_plan());
    await s.payInstallment(s.data.installments.single, '2027-01');
    await s.unpayInstallment(s.data.installments.single, '2027-01');
    await s.afterSave;

    final MoneyData back = projectLedger(s.engine!.ledger, settings: s.data.settings);
    expect(back.installments.single.paidMonths, isEmpty);
    expect(back.installments.single.next()!.number, 1);
  });

  test('shrinking a plan drops the payment rows it no longer has', () async {
    final MoneyStore s = await _signedIn(_Server());
    await s.saveInstallment(_plan(count: 12));
    await s.afterSave;
    final int before = s.engine!.ledger.visible('installment_payments').length;
    expect(before, 12);

    await s.saveInstallment(s.data.installments.single.copyWith(count: 10));
    await s.afterSave;
    expect(s.engine!.ledger.visible('installment_payments'), hasLength(10));
  });

  test('editing a plan keeps the payments already made', () async {
    final MoneyStore s = await _signedIn(_Server());
    await s.saveInstallment(_plan());
    await s.payInstallment(s.data.installments.single, '2027-01');
    await s.saveInstallment(s.data.installments.single.copyWith(name: 'Laptop · Raya'));
    await s.afterSave;

    final MoneyData back = projectLedger(s.engine!.ledger, settings: s.data.settings);
    expect(back.installments.single.name, 'Laptop · Raya');
    expect(back.installments.single.paidMonths, <String>['2027-01']);
  });

  test('deleting a plan removes it and its payments from the model', () async {
    final MoneyStore s = await _signedIn(_Server());
    await s.saveInstallment(_plan(count: 3));
    await s.afterSave;
    await s.deleteInstallment(s.data.installments.single);
    await s.afterSave;

    final MoneyData back = projectLedger(s.engine!.ledger, settings: s.data.settings);
    expect(back.installments, isEmpty);
    expect(s.engine!.ledger.visible('installment_payments'), isEmpty);
  });

  test('a plan with numbers that cannot be a plan is refused before it is written', () async {
    final MoneyStore s = await _signedIn(_Server());
    expect(await s.saveInstallment(_plan().copyWith(total: 0)), isFalse);
    expect(await s.saveInstallment(_plan().copyWith(count: 1)), isFalse);
    expect(s.data.installments, isEmpty);
  });
}
