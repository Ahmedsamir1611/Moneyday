import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/local_cache.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a queued write survives the process', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    final Ledger ledger = Ledger();
    ledger.outbox.add(SyncOp(
      id: 'op-1',
      table: 'entries',
      kind: TableOp.insert,
      row: <String, dynamic>{'id': 'e1', 'amount': 4500, 'kind': 'out'},
      match: <String, dynamic>{'id': 'e1'},
    ));
    await LocalCache.save(prefs, ledger);

    // A fresh read is what a relaunched app does.
    final Ledger reopened = LocalCache.load(prefs);
    expect(reopened.outbox, hasLength(1));
    final SyncOp op = reopened.outbox.single;
    expect(op.id, 'op-1');
    expect(op.table, 'entries');
    expect(op.kind, TableOp.insert);
    expect(op.row['id'], 'e1');
    expect(op.match['id'], 'e1');
  });

  test('an empty outbox leaves no key behind', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await LocalCache.save(prefs, Ledger());
    expect(prefs.getString(LocalCache.kOutbox), isNull);
  });
}
