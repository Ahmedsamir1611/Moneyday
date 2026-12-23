/// The upgrade path, proved on the exact state 0.3.74 leaves behind.
///
/// 0.3.74 wrote his rows to the phone in the clear: the ledger tables, the
/// outbox, and the first-frame display copy, all plaintext JSON under known
/// keys. These tests start from that state - not from a hand-made one that
/// happens to look similar - open the storage layer the way a launch does, and
/// assert the four things that decide whether the upgrade is safe:
///
/// 1. The rows read back the same, through the sealed format.
/// 2. No plaintext ledger, outbox or display-cache key is still readable
///    afterwards.
/// 3. The outbox survives: still queued, still sealed, still sent.
/// 4. A sealed value that cannot be opened does not crash and does not read as
///    an empty account; the local copy is dropped and the account is pulled.
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/display_cache.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/local_cache.dart';
import 'package:moneyday/data/prefs_view.dart';
import 'package:moneyday/data/remote.dart';
import 'package:moneyday/data/secure.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The phone's Keystore, faked: a value goes in and comes back, or the key is
/// gone and nothing opens.
class _Phone {
  bool keyed = true;

  static const String _mark = '${Secure.prefix}b64:';

  Future<String?> seal(String account, String plain) async {
    if (!keyed) return null;
    return '$_mark${base64Encode(utf8.encode('$account|$plain'))}';
  }

  Future<String?> open(String account, String value) async {
    if (!keyed) return null;
    try {
      final String both = utf8.decode(base64Decode(value.substring(_mark.length)));
      final int cut = both.indexOf('|');
      if (both.substring(0, cut) != account) return null;
      return both.substring(cut + 1);
    } catch (_) {
      return null;
    }
  }

  void install() {
    Secure.testSeal = seal;
    Secure.testOpen = open;
    Secure.testSelfTest = (String _) async => keyed;
    Secure.testHasKey = (String _) async => keyed;
  }
}

class _Remote implements Remote {
  final Map<String, List<Row>> rows = <String, List<Row>>{};
  final List<Row> written = <Row>[];

  @override
  Future<List<Row>> selectSince(
    String table,
    String sinceIso, {
    int limit = 500,
    String? sinceId,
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

const String _account = 'ahmed@example.com';

const String _entryRows =
    '[{"id":"e1","occurred_on":"2026-12-01","amount":250.5,"kind":"out",'
    '"account_id":"a1","merchant":"Carrefour","rev":1}]';
const String _accountRows =
    '[{"id":"a1","name":"CIB","kind":"bank","opening":1000,"rev":1}]';

SyncOp _queuedWrite() => SyncOp(
  id: 'op-1',
  table: 'entries',
  kind: TableOp.insert,
  row: <String, dynamic>{
    'id': 'e2',
    'occurred_on': '2026-12-11',
    'amount': 60.0,
    'kind': 'out',
    'account_id': 'a1',
    'merchant': 'Bakery',
  },
  match: <String, dynamic>{'id': 'e2'},
);

/// Exactly what 0.3.74 leaves on the phone: every value in the clear, under the
/// keys that build wrote.
Future<SharedPreferences> _stateOf0374() async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    LocalCache.kSchema: LocalCache.schema,
    LocalCache.kWatermarks: '{"entries":"2026-12-01T00:00:00.000Z"}',
    LocalCache.keyOf('entries'): _entryRows,
    LocalCache.keyOf('accounts'): _accountRows,
    LocalCache.kOutbox: jsonEncode(<Row>[_queuedWrite().toJson()]),
    // The first-frame copy, also plaintext.
    DisplayCache.kMeta: jsonEncode(<String, dynamic>{
      'schema': DisplayCache.schema,
      'owner': _account,
      'savedAt': DateTime.now().millisecondsSinceEpoch,
    }),
    DisplayCache.keyOf('entries'): _entryRows,
    DisplayCache.keyOf('accounts'): _accountRows,
    // The document the old build also kept, which the launch clears.
    'money-tracker.session': 'account',
    'money-tracker.email': _account,
  });
  return SharedPreferences.getInstance();
}

/// Every key that still holds one of his rows in the clear.
List<String> _plaintextLeft(SharedPreferences prefs) {
  final List<String> left = <String>[];
  void check(String key, String what) {
    final String? value = prefs.getString(key);
    if (value == null || value.isEmpty) return;
    left.add('$what ($key)');
  }

  for (final String table in LocalCache.tables) {
    check(LocalCache.keyOf(table), 'ledger $table');
  }
  check(LocalCache.kOutbox, 'outbox');
  for (final String table in DisplayCache.tables) {
    check(DisplayCache.keyOf(table), 'display $table');
  }
  check(DisplayCache.kMeta, 'display meta');
  return left;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Phone phone;
  setUp(() {
    phone = _Phone()..install();
    Secure.enable();
  });
  tearDown(() {
    Secure.resetForTest();
    Secure.enabled = false;
  });

  test('the rows 0.3.74 left read back the same, and nothing of them stays in the clear', () async {
    final SharedPreferences prefs = await _stateOf0374();
    expect(_plaintextLeft(prefs), isNotEmpty, reason: 'the starting state is 0.3.74');

    final CacheRead read = await LocalCache.secure(prefs, account: _account);
    await DisplayCache.secure(prefs, owner: _account);

    // 1. Same rows, through the sealed format.
    expect(read.locked, isFalse);
    expect(read.ledger.visible('entries').length, 1);
    expect(read.ledger.visible('entries').first['merchant'], 'Carrefour');
    expect(read.ledger.visible('entries').first['amount'], 250.5);
    expect(read.ledger.visible('accounts').first['name'], 'CIB');

    // The display copy reads back too, from the sealed value.
    final Map<String, dynamic>? shown =
        await DisplayCache.read(LivePrefs(prefs), owner: _account);
    expect(shown, isNotNull);
    expect(jsonEncode(shown!['entries']), contains('Carrefour'));

    // 2. No plaintext ledger, outbox or display-cache key is readable now.
    expect(_plaintextLeft(prefs), isEmpty);
    expect(prefs.getBool(LocalCache.kSealed), isTrue);
    // And the sealed copies are really sealed, not a rename.
    for (final String table in <String>['entries', 'accounts']) {
      final String sealed = prefs.getString(
        LocalCache.sealedOf(LocalCache.keyOf(table)),
      )!;
      expect(sealed.startsWith(Secure.prefix), isTrue);
      expect(sealed.contains('Carrefour'), isFalse);
    }
  });

  test('the outbox survives the upgrade: still queued, still sealed, still sent', () async {
    final SharedPreferences prefs = await _stateOf0374();

    final CacheRead read = await LocalCache.secure(prefs, account: _account);

    // Still queued, and it is the same write.
    expect(read.ledger.outbox.length, 1);
    expect(read.ledger.outbox.first.id, 'op-1');
    expect(read.ledger.outbox.first.row['merchant'], 'Bakery');
    // Still sealed on the disk.
    expect(prefs.getString(LocalCache.kOutbox), isNull);
    final String sealedOutbox =
        prefs.getString(LocalCache.sealedOf(LocalCache.kOutbox))!;
    expect(sealedOutbox.startsWith(Secure.prefix), isTrue);
    expect(sealedOutbox.contains('Bakery'), isFalse);

    // Still sent: the queued write goes up on the first sync after the upgrade.
    final _Remote remote = _Remote();
    final SyncEngine engine = SyncEngine(ledger: read.ledger, remote: remote);
    await engine.sync(pull: false);

    expect(remote.written.length, 1);
    expect(remote.written.first['id'], 'e2');
    expect(remote.written.first['merchant'], 'Bakery');
    expect(read.ledger.outbox, isEmpty, reason: 'the write was accepted');
  });

  test('a sealed copy that cannot be opened does not crash and does not read as an empty account', () async {
    final SharedPreferences prefs = await _stateOf0374();
    await LocalCache.secure(prefs, account: _account);
    await DisplayCache.secure(prefs, owner: _account);

    // The key is gone - a restored phone, a wiped Keystore.
    phone.keyed = false;

    final CacheRead read = await LocalCache.secure(prefs, account: _account);
    expect(read.locked, isTrue, reason: 'the app is told, not shown nothing');
    expect(read.ledger.visible('entries'), isEmpty);
    // The bytes are still on the disk: nothing was deleted to get here.
    expect(
      prefs.getString(LocalCache.sealedOf(LocalCache.keyOf('entries'))),
      isNotNull,
    );

    // The display copy draws nothing rather than a half account.
    expect(await DisplayCache.read(LivePrefs(prefs), owner: _account), isNull);
    // The launch itself survives it. A signed-in launch draws the account, not
    // the copy, so the banner belongs to the account path (which sets it from
    // its own read) and not to this one: what matters here is that nothing was
    // drawn from a copy that could not be opened.
    final MoneyStore store = MoneyStore();
    await store.load();
    expect(store.data.entries, isEmpty);
    expect(store.hasLocalData, isFalse, reason: 'the shape is the honest state');
  });

  test('a phone that cannot seal migrates nothing and loses nothing', () async {
    final SharedPreferences prefs = await _stateOf0374();
    phone.keyed = false;

    final CacheRead read = await LocalCache.secure(prefs, account: _account);

    expect(read.locked, isFalse);
    expect(read.ledger.visible('entries').first['merchant'], 'Carrefour');
    expect(prefs.getString(LocalCache.keyOf('entries')), _entryRows);
    expect(prefs.getBool(LocalCache.kSealed), isNull);
  });
}
