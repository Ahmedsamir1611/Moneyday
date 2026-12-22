/// The language and the accent he chose are what the next launch opens with.
///
/// He changed both in Settings - Arabic and teal - and the Home screen drew
/// English and blue. Closing and reopening brought Arabic and teal back, so the
/// values were stored and the first frame was drawing defaults before they
/// arrived. On an account launch nothing of the settings was written to the
/// device at all: `_persist` returned before the local copy.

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

/// An account launch, with the account's own copy still saying English and the
/// blue accent - the older values the profile holds.
Future<MoneyStore> _launch({Map<String, dynamic>? profile}) async {
  final MoneyStore s = MoneyStore();
  await s.load();
  MoneyStore.pushOverride = () async => null;
  MoneyStore.refreshOverride = () async => null;
  MoneyStore.readProfileOverride = () async => profile;
  s.engineFactory = (Ledger l) => SyncEngine(ledger: l, remote: _Server());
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
  });

  test('both settings come back exactly as he chose them', () async {
    final MoneyStore first = await _launch();
    await first.setLang('ar');
    await first.setAccent('teal');
    expect(first.uiLang, 'ar');
    expect(first.data.settings.accent, 'teal');

    // A cold start over the same phone, with the account still holding the
    // older values.
    final MoneyStore cold = await _launch(
      profile: <String, dynamic>{
        'id': 'u1',
        'display_name': 'Ahmed',
        'lang': 'en',
        'accent': 'blue',
      },
    );
    expect(
      cold.uiLang,
      'ar',
      reason: 'the first frame draws the language he chose',
    );
    expect(
      cold.data.settings.accent,
      'teal',
      reason: 'and the accent, before the account is asked anything',
    );
    await cold.pullProfile();
    expect(cold.uiLang, 'ar', reason: "the account's older value does not win");
    expect(cold.data.settings.accent, 'teal');
  });

  test('a phone that never chose still takes the account\'s settings', () async {
    final MoneyStore cold = await _launch(
      profile: <String, dynamic>{
        'id': 'u1',
        'display_name': 'Ahmed',
        'lang': 'ar',
        'accent': 'teal',
      },
    );
    await cold.pullProfile();
    expect(cold.uiLang, 'ar');
    expect(cold.data.settings.accent, 'teal');
  });
}
