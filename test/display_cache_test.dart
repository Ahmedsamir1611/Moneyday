/// The copy the phone draws on the first frame.
///
/// A signed-in launch used to open on a shimmer and wait for the network to say
/// what it already knew. What is drawn now is the account's own last answer, and
/// these tests are about the two things that must never happen: showing one
/// account's money on another account's phone, and letting a copy that was
/// never confirmed become something the app sends.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/display_cache.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/remote.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The account's database, holding what the test says and recording every write
/// it is handed.
class _FakeRemote implements Remote {
  _FakeRemote(this.rows);

  final Map<String, List<Row>> rows;
  final List<Row> written = <Row>[];

  @override
  Future<List<Row>> selectSince(
    String table,
    String sinceIso, {
    int limit = 500,
  }) async => rows[table] ?? const <Row>[];

  @override
  Future<Row?> selectOne(String table, Row match) async => null;

  @override
  Future<Row?> insert(String table, Row row) async {
    written.add(row);
    return <String, dynamic>{...row, 'rev': 1};
  }

  @override
  Future<Row?> update(
    String table,
    Row match,
    Row patch,
    int expectedRev,
  ) async {
    written.add(patch);
    return <String, dynamic>{...match, ...patch, 'rev': expectedRev + 1};
  }

  @override
  Future<Row?> upsert(String table, Row row, String onConflict) async {
    written.add(row);
    return <String, dynamic>{...row, 'rev': 1};
  }
}

MoneyData _data({String merchant = 'Carrefour'}) => MoneyData(
  settings: Settings(name: 'Ahmed', theme: 'light'),
  entries: <Entry>[
    Entry(
      id: 'e1',
      date: '2026-12-10',
      amount: 465,
      type: 'out',
      accountId: 'a1',
      merchant: merchant,
      month: '2026-12',
    ),
  ],
  accounts: <Account>[
    Account(id: 'a1', name: 'CIB', kind: 'bank', opening: 1000),
  ],
  categories: <Category>[],
  budgets: <String, double>{},
  goals: <Goal>[],
  bills: <Bill>[],
);

Future<SharedPreferences> _signedIn(String owner) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kSession: 'account',
    MoneyStore.kEmail: owner,
    MoneyStore.kToken: 'token',
  });
  return SharedPreferences.getInstance();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a launch draws the account\'s last answer instead of a shape', () async {
    final SharedPreferences prefs = await _signedIn('a@example.com');
    await DisplayCache.save(prefs, owner: 'a@example.com', data: _data());

    final MoneyStore store = MoneyStore();
    await store.load();

    expect(store.data.entries.map((Entry e) => e.id).toList(), <String>['e1']);
    expect(store.data.accounts.map((Account a) => a.id).toList(), <String>['a1']);
    // The skeleton is what a phone with nothing draws. This one has something.
    expect(store.hasLocalData, isTrue);
    // And the mode he chose comes with it, so the first frame is not painted in
    // the default and swapped a moment later.
    expect(store.data.settings.theme, 'light');
  });

  test('another account\'s copy is never drawn', () async {
    final SharedPreferences prefs = await _signedIn('b@example.com');
    await DisplayCache.save(prefs, owner: 'a@example.com', data: _data());

    final MoneyStore store = MoneyStore();
    await store.load();

    expect(store.data.entries, isEmpty);
    expect(store.data.accounts, isEmpty);
    expect(store.hasLocalData, isFalse, reason: 'the shape is the honest state');
  });

  test('a copy older than a week is not drawn', () async {
    final SharedPreferences prefs = await _signedIn('a@example.com');
    await DisplayCache.save(prefs, owner: 'a@example.com', data: _data());
    // Push the copy back past its life.
    final String meta = prefs.getString(DisplayCache.kMeta)!;
    final int at = DateTime.now()
        .subtract(const Duration(days: 8))
        .millisecondsSinceEpoch;
    await prefs.setString(
      DisplayCache.kMeta,
      meta.replaceFirst(
        RegExp(r'"savedAt":\d+'),
        '"savedAt":$at',
      ),
    );

    final MoneyStore store = MoneyStore();
    await store.load();

    expect(store.data.entries, isEmpty);
  });

  test('signing out takes the copy off the phone', () async {
    final SharedPreferences prefs = await _signedIn('a@example.com');
    await DisplayCache.save(prefs, owner: 'a@example.com', data: _data());
    final MoneyStore store = MoneyStore();
    await store.load();
    expect(store.data.entries, isNotEmpty);

    await store.signOut();

    for (final String key in DisplayCache.allKeys) {
      expect(prefs.get(key), isNull, reason: '$key must be gone');
    }
  });

  test('the launch reads the values the phone handed over, not the plugin',
      () async {
    // A copy written the normal way, then turned into what the phone sends
    // before the engine is up: every key under the plugin's own prefix.
    final SharedPreferences writer = await _signedIn('a@example.com');
    await DisplayCache.save(writer, owner: 'a@example.com', data: _data());
    final Map<String, Object?> phone = <String, Object?>{};
    for (final String key in writer.getKeys()) {
      phone['flutter.$key'] = writer.get(key);
    }
    // The plugin now holds nothing at all: if the launch read it, it would open
    // empty.
    SharedPreferences.setMockInitialValues(<String, Object>{});

    final MoneyStore store = MoneyStore();
    await store.load(phone: phone);

    expect(store.session, 'account');
    expect(store.data.entries.map((Entry e) => e.id).toList(), <String>['e1']);
    expect(store.data.accounts.map((Account a) => a.id).toList(), <String>['a1']);
    expect(store.loaded, isTrue);
  });

  test('a row he adds before the account is read still goes up', () async {
    final SharedPreferences prefs = await _signedIn('a@example.com');
    await DisplayCache.save(prefs, owner: 'a@example.com', data: _data());
    final MoneyStore store = MoneyStore();
    await store.load();

    // The moment the screen has rows on it and the account has not answered
    // yet: the engine does not exist.
    final bool ok = await store.upsertEntry(
      Entry(
        id: 'e2',
        date: '2026-12-11',
        amount: 50,
        type: 'out',
        accountId: 'a1',
        merchant: 'Uber',
        month: '2026-12',
      ),
    );
    expect(ok, isTrue);

    final _FakeRemote remote = _FakeRemote(<String, List<Row>>{
      'entries': <Row>[],
      'accounts': <Row>[],
    });
    store.engineFactory = (Ledger l) => SyncEngine(ledger: l, remote: remote);
    store.accountEmail = 'a@example.com';
    await store.connectAccount();

    // It travelled to the account in the same sync, and the pull that landed
    // did not take it off the screen. The id on the wire is the row's uuid, so
    // the row is found by what he typed.
    expect(
      remote.written.where((Row r) => r['merchant'] == 'Uber'),
      isNotEmpty,
      reason: 'a row added in that moment must not be lost',
    );
    expect(
      store.data.entries.map((Entry e) => e.merchant),
      contains('Uber'),
    );
  });
}
