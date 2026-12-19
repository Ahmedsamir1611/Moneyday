/// A capture of the Settings page as it now stands, taken by driving the screen:
/// the sheet opens, and the frame is written out. Used to check with the eye
/// that the reports and the backup are what is there, and that nothing named
/// CSV is left on it.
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
import 'package:moneyday/screens/settings_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;

bool _iconsLoaded = false;

Future<void> _loadFonts() async {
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

Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  s.uiLang = 'ar';
  s.lightTheme = false;
  s.data = MoneyData(
    settings: Settings(lang: 'ar', currency: 'EGP', name: 'أحمد'),
    accounts: <Account>[
      Account(
        id: 'a1',
        name: 'Cash',
        kind: 'cash',
        opening: 90000,
        currency: 'EGP',
      ),
    ],
    categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[],
    entries: <Entry>[
      Entry(
        id: 'e1',
        date: '2026-12-10',
        amount: 200,
        type: 'out',
        categoryId: 'food',
        accountId: 'a1',
        month: '2026-12',
      ),
    ],
  );
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    // Settings refreshes the reminders, which needs a time zone database.
    tzdata.initializeTimeZones();
    await _loadFonts();
  });

  testWidgets('Settings shows the reports and the backup, and no CSV', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store();
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final MoneyStrings t = MoneyStrings('ar');
    await tester.pumpWidget(
      MaterialApp(
        home: MoneyScope(
          palette: Palette.dark,
          strings: t,
          rtl: true,
          store: store,
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Builder(
              builder: (BuildContext c) => Scaffold(
                body: Center(child: SettingsButton(store: store)),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(SettingsButton));
    for (int i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    // What must be there.
    expect(find.text(t.reportExcel), findsOneWidget);
    expect(find.text(t.reportPdf), findsOneWidget);
    expect(find.text(t.backupExport), findsWidgets);
    // What must not.
    expect(find.textContaining('CSV'), findsNothing);
    expect(find.textContaining('csv'), findsNothing);

    if (!_iconsLoaded) return;
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/settings_block_ar.png'),
    );
  });
}
