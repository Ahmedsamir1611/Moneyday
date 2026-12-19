/// The background write: every change goes up by itself, one write at a time,
/// and a failure is said out loud at once - this app works on a connection and
/// holds nothing to send later.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _signedIn() async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kSession: 'account',
    MoneyStore.kToken: 'token-for-tests',
  });
  final MoneyStore s = MoneyStore();
  await s.load();
  // This file covers the document path a guest uses. A signed-in phone reads
  // and writes the account itself, and its writes are covered by
  // picture_store_test and profile_sync_test.
  s.databaseMode = false;
  s.data.accounts.clear();
  s.data.entries.clear();
  s.data.budgets.clear();
  // Enough in the account that the new no-negative-balance rule lets these
  // writes through: this file is about syncing, not about balances.
  s.data.accounts.add(
    Account(id: 'a1', name: 'Cash', kind: 'cash', opening: 1000000),
  );
  return s;
}

Entry _entry(int id, double amount, {String date = '2026-12-02'}) => Entry(
  id: '$id',
  date: date,
  amount: amount,
  type: 'out',
  categoryId: '',
  accountId: 'a1',
  month: date.substring(0, 7),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    MoneyStore.pushOverride = null;
  });

  test('two changes in quick succession both travel', () async {
    final MoneyStore s = await _signedIn();
    final List<Map<String, dynamic>> sent = <Map<String, dynamic>>[];
    MoneyStore.pushOverride = () async {
      sent.add(s.localPayloadForAccount());
      return null;
    };

    // Two edits inside the debounce window, which is what a fast pair of taps
    // looks like.
    await s.upsertEntry(_entry(1, 100));
    await s.upsertEntry(_entry(2, 200));
    await Future<void>.delayed(const Duration(milliseconds: 2400));

    expect(sent, isNotEmpty, reason: 'the write ran on its own');
    final List<dynamic> rows = sent.last['entries'] as List<dynamic>;
    expect(rows.length, 2, reason: 'the first change was not lost');
    expect(s.sync, SyncState.idle);
    expect(s.lastSyncedAt, isNotNull);
  });

  test(
    'a write that fails is reported at once, and the next change tries again',
    () async {
      final MoneyStore s = await _signedIn();
      int calls = 0;
      MoneyStore.pushOverride = () async {
        calls++;
        return calls == 1 ? 'Could not reach the account.' : null;
      };

      await s.upsertEntry(_entry(3, 300));
      await Future<void>.delayed(const Duration(milliseconds: 2400));
      expect(calls, 1);
      expect(s.sync, SyncState.failed, reason: 'the first attempt failed');
      expect(s.lastSyncError, isNotEmpty, reason: 'and he was told');
      expect(s.lastSyncedAt, isNull, reason: 'nothing is called saved yet');

      // No timer brings it back: the next change he makes does.
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(calls, 1, reason: 'nothing is retried behind his back');

      await s.upsertEntry(_entry(5, 500));
      await Future<void>.delayed(const Duration(milliseconds: 2400));
      expect(calls, 2);
      expect(s.sync, SyncState.idle);
      expect(s.lastSyncedAt, isNotNull, reason: 'now the server has it');
    },
  );

  test('with no connection the change is refused visibly, not held', () async {
    final MoneyStore s = await _signedIn();
    int calls = 0;
    MoneyStore.pushOverride = () async {
      calls++;
      return 'Could not reach the account.';
    };

    await s.upsertEntry(_entry(4, 400));
    await Future<void>.delayed(const Duration(milliseconds: 2400));
    expect(s.sync, SyncState.failed);
    expect(s.lastSyncError, 'Could not reach the account.');
    expect(
      s.lastSyncedAt,
      isNull,
      reason: 'never says saved without the server',
    );

    // It stays refused: nothing is queued to go later.
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(calls, 1, reason: 'no background retry');
  });

  test(
    'the payload never carries an older copy of a key he did not touch',
    () async {
      final MoneyStore s = await _signedIn();
      // A budget he never edited here, as the account holds it.
      final Map<String, dynamic> theirs = <String, dynamic>{
        'money-tracker.budgets.v1': jsonEncode(<String, dynamic>{
          'coffee': 800.0,
        }),
      };
      s.data.budgets['coffee'] = 500; // an older local copy
      final Map<String, dynamic> out = payloadForWrite(
        rawRemote: theirs,
        decodedRemote: decodePayload(theirs),
        local: s.localPayloadForAccount(),
        touchedBudgets: s.budgetsTouched,
        removedBudgets: s.budgetsRemoved,
      );
      expect(
        out['money-tracker.budgets.v1'],
        jsonEncode(<String, dynamic>{'coffee': 800.0}),
        reason: 'a key he did not touch is left exactly as the account has it',
      );
    },
  );
}
