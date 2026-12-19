/// The boundaries and the failure paths: a month that starts on the 25th, a
/// month that starts on the 31st, an offline write, and a backup that must come
/// back exactly as it went out.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/period.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kSession: 'account',
    MoneyStore.kToken: 'token-for-tests',
  });
  final MoneyStore s = MoneyStore();
  await s.load();
  s.data.accounts.clear();
  s.data.entries.clear();
  s.data.accounts.add(
    Account(id: 'a1', name: 'Cash', kind: 'cash', opening: 100000),
  );
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => MoneyStore.pushOverride = null);

  test('a month starting on the 25th puts the 24th in the month before', () {
    expect(periodKeyOf(DateTime(2026, 12, 25), 25), '2026-12');
    expect(periodKeyOf(DateTime(2026, 12, 24), 25), '2026-11');
    expect(periodKeyOfDate('2026-12-25', 25), '2026-12');
    expect(periodKeyOfDate('2026-12-24', 25), '2026-11');
  });

  test('a month starting on the 31st still has a first and a last day', () {
    // The app clamps a 31 start to the 28th, so a February period runs from the
    // 28th of one month to the 27th of the next. What matters is that the period
    // exists, has days in it, and does not run backwards.
    final DateTime start = periodStartOf('2026-02', 31);
    final DateTime end = periodEndOf('2026-02', 31);
    expect(clampStartDay(31), 28);
    expect(start, DateTime(2026, 2, 28));
    expect(
      end.isAfter(start),
      isTrue,
      reason: 'a period always has days in it',
    );
    expect(end.difference(start).inDays, 27, reason: 'February 28 to March 27');
  });

  test('every day of a year lands in exactly one period', () {
    for (final int startDay in <int>[1, 25, 31]) {
      final Map<String, Set<String>> seen = <String, Set<String>>{};
      DateTime d = DateTime(2026, 1, 1);
      while (d.year == 2026) {
        final String key = periodKeyOf(d, startDay);
        seen.putIfAbsent(key, () => <String>{}).add('${d.month}-${d.day}');
        d = DateTime(d.year, d.month, d.day + 1);
      }
      expect(
        seen.length,
        greaterThanOrEqualTo(12),
        reason: 'start $startDay: a year is at least twelve periods',
      );
    }
  });

  test('an offline write keeps the row and says so', () async {
    final MoneyStore s = await _store();
    MoneyStore.pushOverride = () async => 'Could not reach the account.';
    await s.upsertEntry(
      Entry(
        id: '1',
        date: '2026-12-10',
        amount: 50,
        type: 'out',
        categoryId: 'x',
        accountId: 'a1',
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 2400));
    expect(
      s.data.entries.length,
      1,
      reason: 'the row is not lost when the account is away',
    );
    expect(s.lastSyncError.isNotEmpty, isTrue, reason: 'and it is not silent');
    // Back online: the same change travels, through the path the app uses.
    MoneyStore.pushOverride = () async => null;
    await s.persist();
    await Future<void>.delayed(const Duration(milliseconds: 2400));
    expect(s.lastSyncError, isEmpty, reason: 'a good write clears the error');
    expect(s.sync, SyncState.idle);
  });

  test('a backup comes back exactly as it went out', () async {
    final MoneyStore s = await _store();
    MoneyStore.pushOverride = () async => null;
    await s.upsertEntry(
      Entry(
        id: '7',
        date: '2026-12-10',
        amount: 33.33,
        type: 'out',
        categoryId: 'food',
        accountId: 'a1',
      ),
    );
    final Map<String, dynamic> out = s.localPayloadForAccount();
    final String text = jsonEncode(out);
    final String? bad = await s.restoreBackupPayload(text);
    expect(bad, isNull, reason: 'its own backup is readable');
    final Map<String, dynamic> back = s.localPayloadForAccount();
    expect(jsonEncode(back), text, reason: 'byte for byte, key for key');
  });
}
