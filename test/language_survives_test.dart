/// His language survives a cold start.
///
/// He set the app to Arabic, it took effect, and after closing and reopening it
/// came back in English. The choice was stored - in this phone's settings and
/// in the account's profile - but nothing read it back into the one field the
/// screens draw from, so every launch started from the English default.

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/remote.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements Remote {
  final Map<String, Map<String, Row>> tables = <String, Map<String, Row>>{};

  @override
  Future<List<Row>> selectSince(String table, String sinceIso,
          {int limit = 500, String? sinceId}) async =>
      <Row>[for (final Row r in (tables[table] ?? <String, Row>{}).values) r];

  @override
  Future<Row?> selectOne(String table, Row match) async => null;

  @override
  Future<Row?> insert(String table, Row row) async {
    final Row stored = <String, dynamic>{...row, 'rev': 1};
    (tables[table] ??= <String, Row>{})[rowKey(table, row)] = stored;
    return stored;
  }

  @override
  Future<Row?> update(String table, Row match, Row patch, int rev) async => null;

  @override
  Future<Row?> upsert(String table, Row row, String onConflict) async =>
      insert(table, row);
}

Future<MoneyStore> _launch(_Server server, {Map<String, dynamic>? profile}) async {
  final MoneyStore s = MoneyStore();
  await s.load();
  MoneyStore.pushOverride = () async => null;
  MoneyStore.refreshOverride = () async => null;
  MoneyStore.readProfileOverride = () async => profile;
  s.engineFactory = (Ledger l) => SyncEngine(ledger: l, remote: server);
  await s.connectAccount();
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{
      MoneyStore.kSession: 'account',
      MoneyStore.kToken: 'token',
      MoneyStore.kEmail: 'ahmed@example.com',
    });
  });

  tearDown(() {
    MoneyStore.pushOverride = null;
    MoneyStore.refreshOverride = null;
    MoneyStore.readProfileOverride = null;
    MoneyStore.saveProfileOverride = null;
  });

  test('the language he chose is the language the next launch opens in',
      () async {
    final _Server server = _Server();
    final Map<String, dynamic> accountRow = <String, dynamic>{
      'id': 'u1',
      'display_name': 'Ahmed',
      'lang': 'en',
    };
    final List<Row> written = <Row>[];
    MoneyStore.saveProfileOverride = (Row patch) async => written.add(patch);
    final MoneyStore first = await _launch(server, profile: accountRow);
    await first.setLang('ar');
    expect(first.uiLang, 'ar');

    // The choice goes to the account, which is where this app keeps it: the
    // phone keeps no copy of its own in database mode.
    for (final Row patch in written) {
      accountRow.addAll(patch);
    }
    expect(accountRow['lang'], 'ar', reason: 'the choice reached the profile');

    // A cold start over that account.
    final MoneyStore cold = await _launch(_Server(), profile: accountRow);
    await cold.pullProfile();
    expect(
      cold.uiLang,
      'ar',
      reason: 'the language the account holds is the language it opens in',
    );
    expect(cold.data.settings.lang, 'ar');
  });

  test('a phone that never chose takes the account\'s language', () async {
    final MoneyStore cold = await _launch(
      _Server(),
      profile: <String, dynamic>{'id': 'u1', 'display_name': 'Ahmed', 'lang': 'ar'},
    );
    await cold.pullProfile();
    expect(
      cold.uiLang,
      'ar',
      reason: 'nothing was chosen here, so the account decides',
    );
  });
}
