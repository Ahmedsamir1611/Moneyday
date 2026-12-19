/// Captures of the queued state: the quiet line on Home and the word on the
/// Activity row, taken from a store whose outbox still holds the write.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/activity_screen.dart';
import 'package:moneyday/screens/home_screen_b.dart';
import 'package:shared_preferences/shared_preferences.dart';

bool _iconsLoaded = false;

Future<void> _loadFonts() async {
  const Map<String, List<String>> faces = <String, List<String>>{
    'Plex': <String>[
      'assets/fonts/IBMPlexSans-Regular.ttf',
      'assets/fonts/IBMPlexSans-Medium.ttf',
      'assets/fonts/IBMPlexSans-SemiBold.ttf',
      'assets/fonts/IBMPlexSans-Bold.ttf',
    ],
    // All four weights: only Bold was loaded before, so every regular-weight
    // Arabic label came out as a blank bar on this screen while the same run
    // rendered Activity correctly.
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
    _iconsLoaded = true;
    final FontLoader loader = FontLoader('MaterialIcons')
      ..addFont(
        File(icons)
            .readAsBytes()
            .then((List<int> b) => ByteData.view(Uint8List.fromList(b).buffer)),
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

Future<MoneyStore> _queuedStore() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  s.uiLang = 'ar';
  s.lightTheme = false;
  final String today = DateTime.now()
      .toIso8601String()
      .substring(0, 10)
      .replaceAll('-', '');
  s.data = MoneyData(
    settings: Settings(lang: 'ar'),
    accounts: <Account>[
      Account(id: 'a1', name: 'CIB', opening: 400000, currency: 'EGP'),
    ],
    categories: <Category>[
      Category(id: 'food', en: 'Food', ar: 'الأكل'),
      Category(id: 'groceries', en: 'Groceries', ar: 'بقالة', group: 'food'),
    ],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[],
    entries: <Entry>[
      Entry(
        id: 'e1',
        date: today,
        amount: 12500,
        type: 'out',
        categoryId: 'groceries',
        accountId: 'a1',
        merchant: 'سوبر ماركت',
        month: today.substring(0, 6),
        time: '14:20',
      ),
    ],
  );
  final Ledger l = Ledger();
  l.outbox.add(
    SyncOp(
      id: 'op-1',
      table: 'entries',
      kind: TableOp.insert,
      row: <String, dynamic>{'id': 'e1'},
      match: <String, dynamic>{'id': 'e1'},
    ),
  );
  s.ledgerCache = l;
  return s;
}

Widget _frame(MoneyStore store, Widget child, {bool material = false}) =>
    MaterialApp(
      home: MoneyScope(
        palette: Palette.dark,
        strings: MoneyStrings('ar'),
        rtl: true,
        store: store,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: material
              ? Material(color: Colors.transparent, child: child)
              : child,
        ),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadFonts);

  testWidgets('Home carries a quiet line while a write is queued', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _queuedStore();
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _frame(
        store,
        HomeScreenB(
          store: store,
          onOpenActivity: () {},
          onSelectTab: (int _) {},
        ),
      ),
    );
    for (int i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining('لسه ما وصلش'), findsOneWidget);
    if (!_iconsLoaded) return;
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/pending_home_ar.png'),
    );
  });

  testWidgets('the Activity row says the write has not reached the server', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _queuedStore();
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _frame(store, ActivityScreen(store: store), material: true),
    );
    for (int i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining('لسه ما وصلش'), findsOneWidget);
    if (!_iconsLoaded) return;
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/pending_activity_ar.png'),
    );
  });
}
