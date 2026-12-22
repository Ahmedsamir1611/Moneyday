/// A capture of the rows that need an account: a message was read with no
/// confirmed account, so the row is in the ledger with no balance behind it and
/// the page asks him where it belongs.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/automation_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _store({String lang = 'ar'}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  s.uiLang = lang;
  s.data = MoneyData(
    settings: Settings(lang: lang),
    accounts: <Account>[
      Account(id: 'a1', name: 'Cash', kind: 'cash', opening: 90000),
      Account(id: 'a2', name: 'QNB', kind: 'bank', opening: 4200),
      Account(id: 'a3', name: 'National Bank of Egypt', kind: 'bank', opening: 1200),
    ],
    categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[],
    entries: <Entry>[
      Entry(
        id: 'r1',
        date: '2026-12-19',
        amount: 70,
        type: 'out',
        merchant: 'METRO',
        accountId: '',
        month: '2026-12',
        source: 'sms|review|NBE|2026-12-19T19:40:00.000',
      ),
      Entry(
        id: 'r2',
        date: '2026-12-18',
        amount: 1250,
        type: 'out',
        merchant: 'CARREFOUR',
        accountId: '',
        month: '2026-12',
        source: 'sms|review|NBE|2026-12-18T12:10:00.000',
      ),
    ],
  );
  return s;
}

bool _iconsLoaded = false;

Future<void> _loadFonts() async {
  const Map<String, List<String>> faces = <String, List<String>>{
    'Plex': <String>[
      'assets/fonts/IBMPlexSans-Regular.ttf',
      'assets/fonts/IBMPlexSans-Medium.ttf',
      'assets/fonts/IBMPlexSans-SemiBold.ttf',
      'assets/fonts/IBMPlexSans-Bold.ttf',
    ],
    'PlexArabic': <String>['assets/fonts/IBMPlexSansArabic-Bold.ttf'],
  };
  for (final MapEntry<String, List<String>> e in faces.entries) {
    final FontLoader loader = FontLoader(e.key);
    for (final String file in e.value) {
      loader.addFont(rootBundle.load(file));
    }
    await loader.load();
  }
  // The icon font lives in the Flutter SDK, not in the app's assets, and the
  // test renderer has none of its own: without it every icon is a box.
  const String icons =
      '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  if (File(icons).existsSync()) {
    final FontLoader loader = FontLoader('MaterialIcons')
      ..addFont(
        File(icons)
            .readAsBytes()
            .then((List<int> b) => ByteData.view(Uint8List.fromList(b).buffer)),
      );
    await loader.load();
    _iconsLoaded = true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadFonts);

  testWidgets('the rows that need an account are on the page', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store();
    tester.view.physicalSize = const Size(390, 1500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: MoneyScope(
          palette: Palette.dark,
          strings: MoneyStrings('ar'),
          rtl: true,
          store: store,
          child: Builder(
            builder: (BuildContext c) => TextButton(
              onPressed: () => showAutomationPage(c, store: store),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    for (int i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final Finder title = find.text('صفوف محتاجة حسابك');
    expect(title, findsOneWidget);
    expect(find.text('METRO'), findsOneWidget);
    expect(find.text('CARREFOUR'), findsOneWidget);
    // The whole page, so the section can be seen in its place.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -260));
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    if (!_iconsLoaded) return;
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/automation_review_ar.png'),
    );
  });
}
