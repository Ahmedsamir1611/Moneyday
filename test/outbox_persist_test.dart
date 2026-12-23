import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/local_cache.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a queued write survives the process', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    final Ledger ledger = Ledger();
    ledger.outbox.add(
      SyncOp(
        id: 'op-1',
        table: 'entries',
        kind: TableOp.insert,
        row: <String, dynamic>{'id': 'e1', 'amount': 4500, 'kind': 'out'},
        match: <String, dynamic>{'id': 'e1'},
      ),
    );
    await LocalCache.save(prefs, ledger);

    // A fresh read is what a relaunched app does.
    final Ledger reopened = (await LocalCache.load(prefs)).ledger;
    expect(reopened.outbox, hasLength(1));
    final SyncOp op = reopened.outbox.single;
    expect(op.id, 'op-1');
    expect(op.table, 'entries');
    expect(op.kind, TableOp.insert);
    expect(op.row['id'], 'e1');
    expect(op.match['id'], 'e1');
  });

  test('a queued entry reads as queued, and a landed one does not', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    await store.load();
    final Ledger ledger = Ledger();
    ledger.outbox.add(
      SyncOp(
        id: 'op-2',
        table: 'entries',
        kind: TableOp.insert,
        row: <String, dynamic>{'id': 'e2'},
        match: <String, dynamic>{'id': 'e2'},
      ),
    );
    store.ledgerCache = ledger;
    expect(store.entryPending('e2'), isTrue);
    expect(store.pendingWrites, 1);
    // A parked operation is one the engine gave up on and reported; it is not
    // "on its way", so it does not count as waiting.
    ledger.outbox.single.parked = true;
    expect(store.entryPending('e2'), isFalse);
    expect(store.pendingWrites, 0);
    ledger.outbox.clear();
    expect(store.entryPending('e2'), isFalse);
  });

  test('an empty outbox leaves no key behind', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await LocalCache.save(prefs, Ledger());
    expect(prefs.getString(LocalCache.kOutbox), isNull);
  });
}
