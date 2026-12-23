/// What the launch says about the copy on the phone, and when it stops saying
/// it.
///
/// He was shown "the copy on this phone is locked" on a phone that was not
/// locked: the first frame came up signed out, the sealed ledger belonged to his
/// account, and a phone with no account asked the Keystore for the wrong key.
/// These tests hold the three rules that came out of it:
///
/// * a signed-out launch draws nothing of an account's sealed copy and does not
///   call the phone locked;
/// * the banner follows the account's own copy, so signing in clears it in the
///   same run;
/// * a sealed copy that will not open falls back to the plaintext beside it
///   instead of reporting the account as empty.
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/local_cache.dart';
import 'package:moneyday/data/remote.dart';
import 'package:moneyday/data/secure.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The phone's Keystore, faked: it seals under the account that asks, and the
/// key can be taken away.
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
  _Remote(this.rows);

  final Map<String, List<Row>> rows;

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
  Future<Row?> insert(String table, Row row) async => <String, dynamic>{...row, 'rev': 1};

  @override
  Future<Row?> update(
    String table,
    Row match,
    Row patch,
    int expectedRev,
  ) async => <String, dynamic>{...match, ...patch, 'rev': expectedRev + 1};

  @override
  Future<Row?> upsert(String table, Row row, String onConflict) async =>
      <String, dynamic>{...row, 'rev': 1};
}

const String _account = 'ahmed@example.com';

const String _entries =
    '[{"id":"e1","occurred_on":"2026-12-01","amount":250.5,"kind":"out",'
    '"account_id":"a1","merchant":"Carrefour","rev":1}]';

/// A phone that was signed in, sealed its ledger under his account, and is now
/// opened signed out: the session keys are gone, the rows are not.
Future<SharedPreferences> _sealedUnderHisAccount({bool keyed = true}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    LocalCache.kSchema: LocalCache.schema,
    LocalCache.kSealed: true,
    LocalCache.keyOf('entries'): _entries,
  });
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  await LocalCache.save(prefs, Ledger()..put('entries', jsonDecode(_entries)[0] as Row),
      account: _account);
  return prefs;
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

  test('a signed-out launch does not call an account\'s sealed copy locked', () async {
    final SharedPreferences prefs = await _sealedUnderHisAccount();
    final String sealed =
        prefs.getString(LocalCache.sealedOf(LocalCache.keyOf('entries')))!;

    final CacheRead read = await LocalCache.secure(prefs, account: '');

    expect(read.locked, isFalse, reason: 'nobody is locked out of their own phone');
    expect(read.ledger.visible('entries'), isEmpty, reason: 'not his rows, not drawn');
    expect(
      prefs.getString(LocalCache.sealedOf(LocalCache.keyOf('entries'))),
      sealed,
      reason: 'nothing was deleted to get here',
    );
  });

  test('the banner follows the account: signing in clears it in the same run', () async {
    // A phone whose key is gone, opened with the address still on it but no
    // session: this is the one state that really is locked, and it says so.
    final SharedPreferences prefs = await _sealedUnderHisAccount(keyed: false);
    await prefs.setString(MoneyStore.kEmail, _account);
    phone.keyed = false;

    final MoneyStore store = MoneyStore();
    await store.load();
    expect(store.localLocked, isTrue, reason: 'his own key cannot open his own rows');

    // He signs in. The account answers with its rows, so the banner has nothing
    // left to describe and goes without a restart.
    phone.keyed = true;
    await prefs.setString(MoneyStore.kSession, 'account');
    await prefs.setString(MoneyStore.kToken, 'token');
    final _Remote remote = _Remote(<String, List<Row>>{
      'entries': <Row>[jsonDecode(_entries)[0] as Row],
      'accounts': <Row>[],
    });
    store.engineFactory = (Ledger l) => SyncEngine(ledger: l, remote: remote);
    store.accountEmail = _account;
    final bool ok = await store.connectAccount();

    expect(ok, isTrue);
    expect(store.localLocked, isFalse, reason: 'the banner outlived the state it named');
    expect(store.data.entries.map((dynamic e) => e.id).toList(), <String>['e1']);
  });

  test('a sealed copy that will not open falls back to the plaintext beside it', () async {
    final SharedPreferences prefs = await _sealedUnderHisAccount();
    // The migration wrote the sealed copy and stopped before it could verify:
    // the plaintext is still there, holding the same rows.
    await prefs.setString(LocalCache.keyOf('entries'), _entries);
    // And now the key is gone, so the sealed copy cannot be opened at all.
    phone.keyed = false;

    final CacheRead read = await LocalCache.secure(prefs, account: _account);

    expect(read.locked, isFalse, reason: 'the rows are readable, so nothing is locked');
    expect(read.ledger.visible('entries').first['merchant'], 'Carrefour');
  });
}
