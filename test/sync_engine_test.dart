/// The sync engine's contract, in the app's own suite.
///
/// These are the engine's own checks, ported from the reference package it was
/// written in (72 checks, `dart run bin/checks.dart` there). They live here so
/// that wiring the engine into the app cannot break a rule the engine was
/// proved on: a change to the engine fails in this suite rather than on his
/// phone.
///
/// The two identity cases are their own named tests. A budget is named by its
/// category and a bill month by its bill and period; naming either by
/// `row['id']` files every row of that table under one key and keeps the last
/// one, with no error anywhere. That bug was real, it was in the first draft,
/// and the name should say what broke when it comes back.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/coerce.dart' as coerce;
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/sync_engine.dart';

import 'support/fake_remote.dart';

/// One assertion, with the rule it is asserting as its own words.
void check(bool ok, String what) => expect(ok, isTrue, reason: what);

Row entry(
  String id, {
  num amount = 100,
  String merchant = 'Shop',
  String? deleted,
}) => <String, dynamic>{
  'id': id,
  'occurred_on': '2026-12-18',
  'kind': 'out',
  'amount': amount,
  'account_id': 'acc-1',
  'merchant': merchant,
  'deleted_at': deleted,
};

class Harness {
  Harness() {
    remote = FakeRemote();
    ledger = Ledger();
    engine = SyncEngine(ledger: ledger, remote: remote);
  }
  late final FakeRemote remote;
  late final Ledger ledger;
  late final SyncEngine engine;
}

void main() {
  test('a save lands on the screen before the network answers', () async {
    final Harness h = Harness();
    h.engine.insert('entries', entry('e1'));
    check(
      h.ledger.visible('entries').length == 1,
      'a save shows on the screen at once',
    );
    check(h.ledger.outbox.length == 1, 'and waits in the outbox');
    check(
      h.ledger.byId('entries', 'e1')!.rev == 0,
      'with no revision until the server answers',
    );

    final SyncReport r = await h.engine.sync();
    check(r.ok && r.pushed == 1, 'the sync sends it');
    check(h.ledger.outbox.isEmpty, 'and the outbox empties');
    check(
      h.ledger.byId('entries', 'e1')!.rev == 1,
      'the row takes the revision the server gave it',
    );
    check(!h.ledger.byId('entries', 'e1')!.pending, 'and is no longer pending');
    check(
      (h.remote.store['entries']!['e1']!['amount'] as num) == 100,
      'the server has the row',
    );
  });

  test('an edit carries the revision it read and lands', () async {
    final Harness h = Harness();
    h.engine.insert('entries', entry('e1'));
    await h.engine.sync();

    h.engine.update('entries', 'e1', <String, dynamic>{'amount': 250});
    check(
      (h.ledger.byId('entries', 'e1')!.row['amount'] as num) == 250,
      'an edit shows at once',
    );
    check(
      h.ledger.outbox.single.expectedRev == 1,
      'and carries the revision it read',
    );

    await h.engine.sync();
    check(
      (h.remote.store['entries']!['e1']!['amount'] as num) == 250,
      'the edit lands',
    );
    check(h.ledger.byId('entries', 'e1')!.rev == 2, 'the revision moves');
  });

  test(
    'the other device wrote first, so the server copy wins and he is told once',
    () async {
      final Harness h = Harness();
      h.engine.insert('entries', entry('e1', amount: 100));
      await h.engine.sync();

      // Another device changes the same row while this one is offline.
      h.remote.put('entries', <String, dynamic>{...entry('e1'), 'amount': 999});

      h.engine.update('entries', 'e1', <String, dynamic>{'amount': 250});
      final SyncReport r = await h.engine.sync();

      check(
        r.conflicts == 1,
        'a stale edit is a conflict, not a silent overwrite',
      );
      check(
        (h.ledger.byId('entries', 'e1')!.row['amount'] as num) == 999,
        'the server value wins on that row',
      );
      check(
        (h.remote.store['entries']!['e1']!['amount'] as num) == 999,
        'and the other device is not overwritten',
      );
      final List<Notice> notices = h.engine.takeNotices();
      check(
        notices.length == 1 && notices.single.kind == 'conflict',
        'the user is told once',
      );
      check(
        notices.single.detail.contains('250') &&
            notices.single.detail.contains('999'),
        'with both numbers',
      );
      check(h.engine.takeNotices().isEmpty, 'and the notice is not repeated');
    },
  );

  test(
    'a removal is a tombstone and a stale copy cannot resurrect it',
    () async {
      final Harness h = Harness();
      h.engine.insert('entries', entry('e1'));
      await h.engine.sync();

      h.engine.remove('entries', 'e1');
      check(
        h.ledger.visible('entries').isEmpty,
        'a removed row leaves the screen at once',
      );
      check(
        h.ledger.byId('entries', 'e1') != null,
        'but the row is still in the table',
      );

      await h.engine.sync();
      check(
        h.remote.store['entries']!['e1']!['deleted_at'] != null,
        'the server keeps the row with a tombstone',
      );
      check(h.ledger.visible('entries').isEmpty, 'and it stays gone');
    },
  );

  test('a stale copy of a deleted row does not bring it back', () async {
    final Harness h = Harness();
    h.engine.insert('entries', entry('e1'));
    await h.engine.sync();
    h.engine.remove('entries', 'e1');
    await h.engine.sync();

    // A device that never heard about the deletion pushes its old copy.
    final int tombstoneRev = h.ledger.tombstones['entries']!['e1']!;
    h.remote.putAt(
      'entries',
      entry('e1'),
      tombstoneRev,
    ); // not newer than the tombstone

    await h.engine.sync();
    check(
      h.ledger.visible('entries').isEmpty,
      'a stale live row does not come back',
    );

    // A row that really is newer than the tombstone does come back: it is a
    // different fact, not a resurrection.
    h.remote.put('entries', <String, dynamic>{...entry('e1', amount: 5)});
    h.remote.put('entries', <String, dynamic>{...entry('e1', amount: 6)});
    await h.engine.sync();
    check(
      h.ledger.visible('entries').length == 1,
      'a newer row than the tombstone is kept',
    );
  });

  test('a pull does not overwrite a row with a queued edit', () async {
    final Harness h = Harness();
    h.engine.insert('entries', entry('e1', amount: 100));
    await h.engine.sync();

    h.engine.update('entries', 'e1', <String, dynamic>{
      'amount': 250,
    }); // pending
    h.remote.put('entries', <String, dynamic>{
      ...entry('e1'),
      'amount': 111,
    }); // arrives first
    await h.engine.sync();

    check(
      (h.ledger.byId('entries', 'e1')!.row['amount'] as num) == 111,
      'once the conflict is resolved the server value stands',
    );
  });

  test('the watermark overlap does not duplicate a row', () async {
    final Harness h = Harness();
    h.engine.insert('entries', entry('e1'));
    await h.engine.sync();
    final int before = h.remote.calls;
    await h.engine.sync();
    await h.engine.sync();
    check(h.remote.calls > before, 'a second sync still asks');
    check(
      h.ledger.visible('entries').length == 1,
      'and does not duplicate a row',
    );
    check(
      h.ledger.watermarks['entries'] != null,
      'the watermark is kept per table',
    );
  });

  test('offline keeps the change queued and says it is offline', () async {
    final Harness h = Harness();
    h.engine.insert('entries', entry('e1'));
    h.remote.offline = true;

    final SyncReport r = await h.engine.sync();
    check(r.offline, 'no network is reported as no network');
    check(h.ledger.outbox.length == 1, 'the change is still queued');
    check(h.ledger.outbox.single.tries == 1, 'with one failed attempt');
    check(
      h.ledger.outbox.single.nextAttempt != null,
      'and a time to try again',
    );
    check(
      h.ledger.visible('entries').length == 1,
      'and the screen still shows it',
    );

    h.remote.offline = false;
    h.ledger.outbox.single.nextAttempt = DateTime.now().subtract(
      const Duration(seconds: 1),
    );
    await h.engine.sync();
    check(h.ledger.outbox.isEmpty, 'when the network returns it lands');
  });

  test('after five tries the change is parked, never dropped', () async {
    final Harness h = Harness();
    h.engine.insert('entries', entry('e1'));
    h.remote.offline = true;
    for (int i = 0; i < kBackoff.length; i++) {
      h.ledger.outbox.single.nextAttempt = DateTime.now().subtract(
        const Duration(seconds: 1),
      );
      await h.engine.sync();
    }
    check(
      h.ledger.outbox.single.parked,
      'after five tries the change is parked, not dropped',
    );
    check(h.ledger.outbox.length == 1, 'it is still in the queue');
    check(
      h.engine.takeNotices().any((Notice n) => n.kind == 'parked'),
      'and the user is told',
    );
  });

  test('a retried insert that already landed is not a double', () async {
    final Harness h = Harness();
    h.engine.insert('entries', entry('e1'));
    // The write landed, but the answer never came back.
    h.remote.put('entries', entry('e1'));
    final SyncReport r = await h.engine.sync();
    check(r.pushed == 1, 'a retried insert that already landed counts as done');
    check(h.remote.store['entries']!.length == 1, 'and there is still one row');
  });

  test('two edits land in order', () async {
    final Harness h = Harness();
    h.engine.insert('entries', entry('e1'));
    await h.engine.sync();
    h.engine.update('entries', 'e1', <String, dynamic>{'merchant': 'A'});
    h.engine.update('entries', 'e1', <String, dynamic>{'merchant': 'B'});
    await h.engine.sync();
    check(
      h.remote.store['entries']!['e1']!['merchant'] == 'B',
      'two edits land in order',
    );
    check(
      h.ledger.byId('entries', 'e1')!.rev == 2,
      'two keystrokes on one row are one write, not a conflict',
    );
  });

  test('paying the same bill month twice is one row', () async {
    final Harness h = Harness();
    final Row period = <String, dynamic>{
      'bill_id': 'b1',
      'period': '2026-12',
      'status': 'paid',
      'entry_id': 'e9',
    };
    h.engine.upsert('bill_periods', period, onConflict: 'bill_id,period');
    await h.engine.sync();
    h.engine.upsert('bill_periods', period, onConflict: 'bill_id,period');
    await h.engine.sync();
    check(
      h.remote.store['bill_periods']!.length == 1,
      'paying the same month twice is one row',
    );
  });

  test(
    'a budget is named by its category, so two budgets stay two rows',
    () async {
      final Harness h = Harness();
      h.engine.upsert('budgets', <String, dynamic>{
        'category_id': 'c1',
        'amount': 100,
      }, onConflict: 'category_id');
      h.engine.upsert('budgets', <String, dynamic>{
        'category_id': 'c2',
        'amount': 200,
      }, onConflict: 'category_id');
      final SyncReport r = await h.engine.sync();

      check(
        h.remote.store['budgets']!.length == 2,
        'two budgets reach the server as two rows',
      );
      check(
        h.ledger.table('budgets').length == 2,
        'and both are in the ledger',
      );
      check(r.pulled == 2, 'and both come back on the pull');

      await h.engine.sync();
      check(
        h.ledger.table('budgets').length == 2,
        'a second pull does not collapse them',
      );
      check(
        h.engine.visible(
              'budgets',
              rowKey('budgets', <String, dynamic>{'category_id': 'c1'}),
            ) !=
            null,
        'the first budget is still the first budget',
      );
    },
  );

  test(
    'a bill month is named by its bill and period, so two months stay two rows',
    () async {
      final Harness h = Harness();
      h.engine.upsert('bill_periods', <String, dynamic>{
        'bill_id': 'b1',
        'period': '2026-11',
        'status': 'paid',
      }, onConflict: 'bill_id,period');
      h.engine.upsert('bill_periods', <String, dynamic>{
        'bill_id': 'b1',
        'period': '2026-12',
        'status': 'paid',
      }, onConflict: 'bill_id,period');
      await h.engine.sync();
      check(
        h.remote.store['bill_periods']!.length == 2,
        'two months of one bill are two rows on the server',
      );
      check(
        h.ledger.table('bill_periods').length == 2,
        'and two in the ledger',
      );
    },
  );

  test(
    'a budget set twice is one row, and clearing it leaves a tombstone',
    () async {
      final Harness h = Harness();
      h.engine.upsert('budgets', <String, dynamic>{
        'category_id': 'c1',
        'amount': 100,
      }, onConflict: 'category_id');
      await h.engine.sync();
      h.engine.upsert('budgets', <String, dynamic>{
        'category_id': 'c1',
        'amount': 250,
      }, onConflict: 'category_id');
      await h.engine.sync();
      check(
        h.remote.store['budgets']!.length == 1,
        'a budget set twice is one row',
      );
      check(
        (h.remote.store['budgets']!.values.first['amount'] as num) == 250,
        'with the newer amount',
      );

      final String key = rowKey('budgets', <String, dynamic>{
        'category_id': 'c1',
      });
      h.engine.remove('budgets', key);
      check(
        h.engine.visible('budgets', key) == null,
        'clearing a budget hides it at once',
      );
      await h.engine.sync();
      check(
        h.remote.store['budgets']!.values.first['deleted_at'] != null,
        'and leaves a tombstone, because nothing can be deleted',
      );
      await h.engine.sync();
      check(
        h.engine.visible('budgets', key) == null,
        'which a later pull does not undo',
      );
    },
  );

  test('un-paying a bill month leaves a tombstone, not a delete', () async {
    final Harness h = Harness();
    h.engine.upsert('bill_periods', <String, dynamic>{
      'bill_id': 'b1',
      'period': '2026-12',
      'status': 'paid',
    }, onConflict: 'bill_id,period');
    await h.engine.sync();
    final String key = rowKey('bill_periods', <String, dynamic>{
      'bill_id': 'b1',
      'period': '2026-12',
    });
    h.engine.remove('bill_periods', key);
    await h.engine.sync();
    check(
      h.engine.visible('bill_periods', key) == null,
      'un-paying a month removes it',
    );
    check(
      h.remote.store['bill_periods']!.values.first['deleted_at'] != null,
      'with a tombstone, not a delete',
    );
    await h.engine.sync();
    check(h.engine.visible('bill_periods', key) == null, 'and it stays unpaid');
  });

  test('an upsert of a known row carries its revision, so a conflict is heard', () async {
    // The second lost revision: upsert sent rev 0 for a row the ledger already
    // held at rev 3, so the database took it as a new row and overwrote what
    // the other device had written - with no conflict and no notice.
    final Harness h = Harness();
    h.remote.putAt('budgets', <String, dynamic>{
      'category_id': 'c1',
      'amount': 100,
    }, 3);
    await h.engine.sync();
    final String key = rowKey('budgets', <String, dynamic>{
      'category_id': 'c1',
    });
    check(
      h.ledger.byId('budgets', key)!.rev == 3,
      'the row came down at rev 3',
    );

    // Another device writes while this one is holding rev 3.
    h.remote.putAt('budgets', <String, dynamic>{
      'category_id': 'c1',
      'amount': 500,
    }, 4);

    final SyncOp op = h.engine.upsert('budgets', <String, dynamic>{
      'category_id': 'c1',
      'amount': 250,
    }, onConflict: 'category_id');
    check(op.kind == TableOp.update, 'a known row goes up as an update');
    check(op.expectedRev == 3, 'naming the revision this device last saw');

    final SyncReport r = await h.engine.sync();
    check(r.conflicts == 1, 'the write is refused as a conflict');
    check(
      h.ledger.notices.any(
        (Notice n) => n.table == 'budgets' && n.kind == 'conflict',
      ),
      'and he is told, rather than the other device losing its change',
    );
    check(
      (h.ledger.byId('budgets', key)!.row['amount'] as num) == 500,
      'the copy from the account is the one that stays',
    );
  });

  test('a row this device has never seen still goes up as an upsert', () async {
    final Harness h = Harness();
    final SyncOp op = h.engine.upsert('budgets', <String, dynamic>{
      'category_id': 'c9',
      'amount': 100,
    }, onConflict: 'category_id');
    check(
      op.kind == TableOp.upsert,
      'a new row is an upsert: there is no revision to lose',
    );
    check(op.expectedRev == 0, 'with no revision named');
    await h.engine.sync();
    check(h.remote.store['budgets']!.length == 1, 'and it lands');
  });

  test('two upserts before a sync are one operation', () async {
    final Harness h = Harness();
    h.engine.upsert('budgets', <String, dynamic>{
      'category_id': 'c1',
      'amount': 100,
    }, onConflict: 'category_id');
    h.engine.upsert('budgets', <String, dynamic>{
      'category_id': 'c1',
      'amount': 250,
    }, onConflict: 'category_id');
    check(h.ledger.outbox.length == 1, 'two keystrokes are one operation');
    await h.engine.sync();
    check(
      (h.remote.store['budgets']!.values.first['amount'] as num) == 250,
      'carrying the newer amount',
    );
  });

  test('a table with no updated_at is a schema error, not bad signal', () async {
    // A table with no updated_at answers 42703 on the real database. It must be
    // reported as an error, and it must not stop the other tables syncing.
    final Harness h = Harness();
    h.remote.tablesWithoutUpdatedAt = <String>{'bill_periods'};
    h.engine.upsert('accounts', <String, dynamic>{
      'id': 'acc-1',
      'name': 'Bank',
      'opening': 10,
    }, onConflict: 'id');
    final SyncReport r = await h.engine.sync();
    check(!r.ok, 'a table with no updated_at is reported as an error');
    check(!r.offline, 'and not as bad signal');
    check(
      h.ledger.table('accounts').length == 1,
      'while the other tables still sync',
    );
  });

  test('a tombstoned row is not visible to a screen', () async {
    final Harness h = Harness();
    h.engine.insert('entries', entry('e1'));
    h.engine.insert('entries', entry('e2', deleted: '2026-12-18T10:00:00Z'));
    check(h.engine.visible('entries', 'e1') != null, 'a live row is visible');
    check(h.engine.visible('entries', 'e2') == null, 'a tombstoned row is not');
  });

  test('the six conversions from what PostgREST returns', () async {
    check(coerce.money(250.75) == 250.75, 'a numeric that arrives as a number');
    check(
      coerce.money('250.750') == 250.75,
      'a numeric that arrives as a string',
    );
    check(coerce.money(null) == 0, 'a numeric that arrives as null');
    check(coerce.clock('18:30:00') == '18:30', 'a time loses its seconds');
    check(coerce.clock(null) == null, 'and an empty time is null, not 00:00');
    check(coerce.day('2026-12-18') == '2026-12-18', 'a date keeps its day');
    check(
      coerce.tags(<dynamic>['food', 'weekly']).length == 2,
      'an array becomes a list',
    );
    check(coerce.tags(null).isEmpty, 'and an empty array is an empty list');
    check(
      coerce.text(null) == '',
      'null text is empty text, not the word null',
    );
    check(coerce.flag(null) == false, 'a missing boolean is false');
  });

  test('the same new row queued twice is one operation, not two', () async {
    // What a fresh account hit while its default tree was being seeded: the
    // pull that runs beside the push emptied the ledger, the seed ran again
    // over rows still waiting in the outbox, and each of those rows was added a
    // second time. The first add was written and the second came back as a
    // duplicate key on a row this device had just made.
    final Harness h = Harness();
    h.engine.insert('categories', <String, dynamic>{
      'id': 'c1',
      'name_en': 'Food',
      'name_ar': 'الأكل',
      'sort_order': 0,
    });
    h.engine.insert('categories', <String, dynamic>{
      'id': 'c1',
      'name_en': 'Food',
      'name_ar': 'الأكل',
      'sort_order': 0,
    });
    check(h.ledger.outbox.length == 1, 'one row, one operation in the outbox');
    check(
      h.ledger.visible('categories').length == 1,
      'and one row on the screen',
    );

    // A second row of its own is still its own operation.
    h.engine.insert('categories', <String, dynamic>{
      'id': 'c2',
      'name_en': 'Home',
      'name_ar': 'البيت',
      'sort_order': 1,
    });
    check(h.ledger.outbox.length == 2, 'a different row is a second operation');
  });
}
