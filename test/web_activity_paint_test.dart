/// Activity on a window: does the page actually paint at a laptop width?
///
/// The live build shows the rail and nothing else on that screen at 1280 while
/// Home and Analysis paint, and the accessibility tree still holds every row
/// with a real size and no position. A release web build swallows the reason,
/// so this pumps the same screen in a test at the same size, where an exception
/// or a collapsed box is reported instead of being painted away.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/ledger.dart' as ld;
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/remote.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync_engine.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/web/web_activity.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements Remote {
  final Map<String, Map<String, ld.Row>> tables = <String, Map<String, ld.Row>>{};

  @override
  Future<List<ld.Row>> selectSince(String table, String sinceIso,
          {int limit = 500, String? sinceId}) async =>
      <ld.Row>[for (final ld.Row r in (tables[table] ?? <String, ld.Row>{}).values) r];

  @override
  Future<ld.Row?> selectOne(String table, ld.Row match) async => null;

  @override
  Future<ld.Row?> insert(String table, ld.Row row) async {
    final ld.Row stored = <String, dynamic>{...row, 'rev': 1};
    (tables[table] ??= <String, ld.Row>{})[ld.rowKey(table, row)] = stored;
    return stored;
  }

  @override
  Future<ld.Row?> update(String table, ld.Row match, ld.Row patch, int rev) async {
    final Map<String, ld.Row> t = tables[table] ??= <String, ld.Row>{};
    final String key = '${match['id']}';
    final ld.Row base = t[key] ?? <String, dynamic>{};
    final ld.Row stored = <String, dynamic>{...base, ...patch, 'rev': rev + 1};
    t[key] = stored;
    return stored;
  }

  @override
  Future<ld.Row?> upsert(String table, ld.Row row, String onConflict) async =>
      insert(table, row);
}

Future<MoneyStore> _signedIn(_Server server) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kSession: 'account',
    MoneyStore.kToken: 'token',
    MoneyStore.kEmail: 'ahmed@example.com',
  });
  final MoneyStore s = MoneyStore();
  await s.load();
  await s.enterDatabaseMode();
  MoneyStore.pushOverride = () async => null;
  MoneyStore.refreshOverride = () async => null;
  MoneyStore.readProfileOverride = () async => <String, dynamic>{
    'id': 'u1',
    'display_name': 'Ahmed',
  };
  s.engineFactory = (ld.Ledger l) => SyncEngine(ledger: l, remote: server);
  await s.connectAccount();
  await s.saveAccount(
    Account(id: 'a1', name: 'HSBC', currency: 'EGP', kind: 'bank', opening: 50000),
  );
  for (int i = 1; i <= 4; i++) {
    await s.upsertEntry(
      Entry(
        id: 'e$i',
        date: '2026-12-${(20 + i).toString().padLeft(2, '0')}',
        amount: 10.0 + i,
        type: i.isEven ? 'in' : 'out',
        accountId: 'a1',
        categoryId: s.categoryForName('other'),
        merchant: 'Shop $i',
        month: '2026-12',
        time: '1${i % 10}:0${i % 6}',
      ),
    );
  }
  await s.afterSave;
  s.data.month = '2026-12';
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    MoneyStore.pushOverride = null;
    MoneyStore.refreshOverride = null;
    MoneyStore.readProfileOverride = null;
  });

  testWidgets('the activity page paints at a laptop width', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final MoneyStore s = await _signedIn(_Server());

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: const Color(0xFF101014),
          body: MoneyScope(
          palette: Palette.dark,
          strings: MoneyStrings('en'),
          rtl: false,
          store: s,
          child: WebActivity(store: s),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    expect(tester.takeException(), isNull,
        reason: 'building the activity page at 1280 threw');

    // The rows are what the screen is for: if they are not found, they are not
    // on the page at all, whatever the accessibility tree says.
    expect(find.textContaining('Shop'), findsWidgets,
        reason: 'the rows are not painted at 1280');

    // And the day's own figure, the thing this screen just gained.
    final Finder total = find.byWidgetPredicate(
      (Widget w) => w is Text && (w.data ?? '').contains('EGP'),
    );
    expect(total, findsWidgets, reason: 'no figure is painted at 1280');
  });
}
