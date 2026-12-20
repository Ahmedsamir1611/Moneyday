/// The pull reads eight tables, and it reads them together.
///
/// They used to be taken one after another: eight round trips end to end, which
/// on a phone network is what a first launch after an install spent two and a
/// half seconds on. Two things have to stay true now that they overlap: a table
/// the database refuses cannot take the other seven with it, and a phone with no
/// signal still gets one answer rather than eight.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/sync_engine.dart';

import 'support/fake_remote.dart';

Row _entry(String id) => <String, dynamic>{
  'id': id,
  'occurred_on': '2026-12-18',
  'kind': 'out',
  'amount': 100,
  'account_id': 'acc-1',
  'merchant': 'Shop',
};

Row _account(String id) => <String, dynamic>{
  'id': id,
  'name': 'CIB',
  'kind': 'bank',
  'opening_balance': 1000,
};

void main() {
  test('one refused table does not blind the other seven', () async {
    final FakeRemote remote = FakeRemote();
    remote.put('accounts', _account('acc-1'));
    remote.put('entries', _entry('e1'));
    remote.put('entries', _entry('e2'));
    // The database has no updated_at on budgets: a schema fault, not signal.
    remote.tablesWithoutUpdatedAt = <String>{'budgets'};

    final Ledger ledger = Ledger();
    final SyncEngine engine = SyncEngine(ledger: ledger, remote: remote);
    final SyncReport report = await engine.sync();

    expect(
      ledger.visible('entries').length,
      2,
      reason: 'the rows that did arrive are on the phone',
    );
    expect(ledger.visible('accounts').length, 1);
    expect(report.error, contains('budgets'), reason: 'and the fault is named');
    expect(report.offline, isFalse, reason: 'a schema fault is not bad signal');
  });

  test('no signal is one answer, not eight', () async {
    final FakeRemote remote = FakeRemote();
    remote.put('entries', _entry('e1'));
    remote.offline = true;

    final Ledger ledger = Ledger();
    final SyncEngine engine = SyncEngine(ledger: ledger, remote: remote);
    final SyncReport report = await engine.sync();

    expect(report.offline, isTrue);
    expect(report.error.isNotEmpty, isTrue);
    expect(ledger.visible('entries'), isEmpty);
  });

  test('the tables do not need to arrive in order', () async {
    // Entries name an account. The pull merges whatever arrives into the
    // ledger, and the model is built after all of them, so an entries answer
    // that lands before accounts is not a broken launch.
    final FakeRemote remote = FakeRemote();
    remote.put('entries', _entry('e1'));
    remote.put('accounts', _account('acc-1'));

    final Ledger ledger = Ledger();
    final SyncEngine engine = SyncEngine(ledger: ledger, remote: remote);
    final SyncReport report = await engine.sync();

    expect(report.error, isEmpty);
    expect(ledger.visible('accounts').length, 1);
    expect(ledger.visible('entries').length, 1);
    expect(report.pulled, greaterThanOrEqualTo(2));
  });
}
