/// The installments screen as it now stands: the list, one plan opened for its
/// payments, and the new-plan sheet with its month picker.
///
///   INSTALLMENTS_CAPTURE=1 flutter test test/installments_capture_test.dart --update-goldens
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart' hide Row;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/format.dart';
import 'package:moneyday/data/installment.dart';
import 'package:moneyday/data/ledger.dart' as ld;
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/remote.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync_engine.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/bills_screen.dart';
import 'package:moneyday/screens/installments_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements Remote {
  final Map<String, Map<String, ld.Row>> tables = <String, Map<String, ld.Row>>{};

  @override
  Future<List<ld.Row>> selectSince(String table, String sinceIso,
          {int limit = 500, String? sinceId}) async =>
      <ld.Row>[for (final ld.Row r in (tables[table] ?? <String, ld.Row>{}).values) r];

  @override
  Future<ld.Row?> selectOne(String table, ld.Row match) async =>
      (tables[table] ?? <String, ld.Row>{})['${match['id']}'];

  @override
  Future<ld.Row?> insert(String table, ld.Row row) async {
    final ld.Row stored = <String, dynamic>{...row, 'rev': 1};
    (tables[table] ??= <String, ld.Row>{})[ld.rowKey(table, row)] = stored;
    return stored;
  }

  @override
  Future<ld.Row?> update(String table, ld.Row match, ld.Row patch, int rev) async {
    final Map<String, ld.Row> t = tables[table] ??= <String, ld.Row>{};
    final String key = ld.rowKey(table, match);
    final ld.Row stored = <String, dynamic>{...?t[key], ...patch, 'rev': rev + 1};
    t[key] = stored;
    return stored;
  }

  @override
  Future<ld.Row?> upsert(String table, ld.Row row, String onConflict) async =>
      insert(table, row);
}

Future<void> _fonts() async {
  const Map<String, List<String>> faces = <String, List<String>>{
    'Plex': <String>[
      'assets/fonts/IBMPlexSans-Regular.ttf',
      'assets/fonts/IBMPlexSans-Medium.ttf',
      'assets/fonts/IBMPlexSans-SemiBold.ttf',
      'assets/fonts/IBMPlexSans-Bold.ttf',
    ],
    'PlexArabic': <String>[
      'assets/fonts/IBMPlexSansArabic-Regular.ttf',
      'assets/fonts/IBMPlexSansArabic-Medium.ttf',
      'assets/fonts/IBMPlexSansArabic-SemiBold.ttf',
      'assets/fonts/IBMPlexSansArabic-Bold.ttf',
    ],
  };
  const String icons =
      '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  if (File(icons).existsSync()) {
    final FontLoader loader = FontLoader('MaterialIcons')
      ..addFont(
        File(icons).readAsBytes().then(
          (List<int> b) => ByteData.view(Uint8List.fromList(b).buffer),
        ),
      );
    await loader.load();
  }
  for (final MapEntry<String, List<String>> e in faces.entries) {
    final FontLoader loader = FontLoader(e.key);
    for (final String file in e.value) {
      loader.addFont(rootBundle.load(file));
    }
    await loader.load();
  }
}

/// The same two plans with Latin names, for the English shots.
List<Installment> _latin(List<Installment> plans) => <Installment>[
      for (final Installment p in plans)
        Installment(
          id: p.id,
          name: p.id == 'p1' ? 'iPhone 17 · Etisalat' : 'Fridge · B.TECH',
          total: p.total,
          count: p.count,
          firstMonth: p.firstMonth,
          dueDay: p.dueDay,
          paidMonths: p.paidMonths,
        ),
    ];

Future<MoneyStore> _store(List<Installment> plans) async {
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
  s.engineFactory = (ld.Ledger l) => SyncEngine(ledger: l, remote: _Server());
  await s.connectAccount();
  await s.saveAccount(
    Account(id: 'a1', name: 'HSBC', currency: 'EGP', kind: 'bank', opening: 50000),
  );
  for (final Installment plan in plans) {
    await s.saveInstallment(plan);
  }
  await s.afterSave;
  return s;
}

const List<Installment> _plans = <Installment>[
  Installment(
    id: 'p1',
    name: 'iPhone 17 · اتصالات',
    total: 48000,
    count: 12,
    firstMonth: '2026-10',
    dueDay: 5,
    paidMonths: <String>['2026-10', '2026-11', '2026-12'],
  ),
  Installment(
    id: 'p2',
    name: 'Fridge · B.TECH',
    total: 21600,
    count: 6,
    firstMonth: '2026-08',
    dueDay: 20,
    paidMonths: <String>['2026-08', '2026-09', '2026-10', '2026-11', '2026-12'],
  ),
];

Future<void> _pump(
  WidgetTester tester,
  MoneyStore store, {
  required bool dark,
  required bool ar,
}) async {
  final MoneyStrings t = MoneyStrings(ar ? 'ar' : 'en');
  // The app sets the digit shape from the language at launch; a capture that
  // skips it prints Latin digits in an Arabic screen the app never shows.
  setNumeralsForLanguage(ar ? 'ar' : 'en');
  final Palette p = dark ? Palette.dark : Palette.light;
  tester.view.physicalSize = const Size(400, 1000);
  tester.view.devicePixelRatio = 1;
  await tester.pumpWidget(
    MaterialApp(
      // The red ribbon is a capture artifact: it is never on his screen.
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: kFont,
        // Arabic has its own face; without the fallback the whole screen reads
        // as blanks in the Arabic capture.
        fontFamilyFallback: kFontFallback,
        scaffoldBackgroundColor: Colors.transparent,
        colorScheme: ColorScheme.fromSeed(
          seedColor: kAccent,
          brightness: dark ? Brightness.dark : Brightness.light,
        ),
      ),
      home: MoneyScope(
        palette: p,
        strings: t,
        rtl: ar,
        store: store,
        child: InstallmentsScreen(store: store),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}


/// A ring around the one thing the shot is about, drawn over the screen rather
/// than built into it.
class _Ring extends CustomPainter {
  const _Ring(this.rect);
  final Rect rect;

  @override
  void paint(Canvas canvas, Size size) {
    final RRect r = RRect.fromRectAndRadius(rect, const Radius.circular(16));
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..color = kAccent.withValues(alpha: 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..color = kAccent,
    );
  }

  @override
  bool shouldRepaint(_Ring old) => old.rect != rect;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(_fonts);

  tearDown(() {
    MoneyStore.pushOverride = null;
    MoneyStore.refreshOverride = null;
    MoneyStore.readProfileOverride = null;
  });

  testWidgets('the installments list, light', (WidgetTester tester) async {
    await _pump(tester, await _store(_latin(_plans)), dark: false, ar: false);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/installments_list_light.png'),
    );
  }, skip: Platform.environment['INSTALLMENTS_CAPTURE'] != '1');

  testWidgets('the installments list, dark, in Arabic', (WidgetTester tester) async {
    await _pump(tester, await _store(_plans), dark: true, ar: true);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/installments_list_dark_ar.png'),
    );
  }, skip: Platform.environment['INSTALLMENTS_CAPTURE'] != '1');

  testWidgets('one plan opened, for its payments', (WidgetTester tester) async {
    await _pump(tester, await _store(_latin(_plans)), dark: false, ar: false);
    await tester.tap(find.text('iPhone 17 · Etisalat'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/installments_plan_sheet.png'),
    );
  }, skip: Platform.environment['INSTALLMENTS_CAPTURE'] != '1');

  testWidgets('a new plan, and its month picker', (WidgetTester tester) async {
    await _pump(tester, await _store(<Installment>[]), dark: false, ar: false);
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.enterText(find.byType(TextField).at(0), 'Laptop');
    await tester.enterText(find.byType(TextField).at(1), '36000');
    await tester.pump();
    // The save button fades in as the plan becomes saveable; let it finish.
    await tester.pump(const Duration(milliseconds: 300));
    // The sheet as he sees it before the picker opens, then with it open.
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/installments_new_sheet.png'),
    );
    await tester.tap(find.byIcon(Icons.expand_more_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/installments_new_sheet_picker.png'),
    );
  }, skip: Platform.environment['INSTALLMENTS_CAPTURE'] != '1');
  testWidgets('the bills header, and the button that opens installments',
      (WidgetTester tester) async {
    final MoneyStore store = await _store(_latin(_plans));
    await store.upsertBill(
      Bill(id: 'b1', name: 'Internet', amount: 450, day: 8, startMonth: '2026-01'),
    );
    await store.upsertBill(
      Bill(id: 'b2', name: 'Spotify', amount: 79, day: 21, sub: true, startMonth: '2026-01'),
    );
    await store.afterSave;

    final ValueNotifier<Rect?> mark = ValueNotifier<Rect?>(null);
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1;
    final Palette p = Palette.light;
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          fontFamily: kFont,
          fontFamilyFallback: kFontFallback,
          scaffoldBackgroundColor: Colors.transparent,
          colorScheme: ColorScheme.fromSeed(
            seedColor: kAccent,
            brightness: Brightness.light,
          ),
        ),
        home: MoneyScope(
          palette: p,
          strings: const MoneyStrings('en'),
          rtl: false,
          store: store,
          child: Stack(
            children: <Widget>[
              Scaffold(
                backgroundColor: p.canvas,
                body: BillsScreen(store: store),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: ValueListenableBuilder<Rect?>(
                    valueListenable: mark,
                    builder: (BuildContext c, Rect? rect, Widget? _) => rect == null
                        ? const SizedBox.shrink()
                        : CustomPaint(painter: _Ring(rect)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Where the button actually is, measured from the tree, then ringed.
    final Rect r = tester.getRect(find.byKey(const ValueKey<String>('installments-entry')));
    mark.value = r.inflate(5);
    await tester.pump();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/installments_entry_bills_header.png'),
    );
  }, skip: Platform.environment['INSTALLMENTS_CAPTURE'] != '1');
}
