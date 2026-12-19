/// What the restore card looks like, and that another account's copy is not on
/// the screen at all.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/local_cache.dart';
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

String _held(int accounts, int entries, {int ops = 0}) =>
    jsonEncode(<String, dynamic>{
      LocalCache.keyOf('accounts'): jsonEncode(<dynamic>[
        for (int i = 0; i < accounts; i++)
          <String, dynamic>{'id': 'a$i', 'name': 'Cash', 'opening': 500},
      ]),
      LocalCache.keyOf('entries'): jsonEncode(<dynamic>[
        for (int i = 0; i < entries; i++)
          <String, dynamic>{
            'id': 'e$i',
            'occurred_on': '2026-12-10',
            'amount': 100,
          },
      ]),
      if (ops > 0)
        LocalCache.kOutbox: jsonEncode(<dynamic>[
          for (int i = 0; i < ops; i++)
            <String, dynamic>{
              'id': 'op$i',
              'table': 'accounts',
              'kind': 'insert',
            },
        ]),
    });

Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    'money-tracker.stash.v1.ahmed@example.com.2026-12-19T22-40-00': _held(
      1,
      3,
      ops: 1,
    ),
    'money-tracker.stash.v1.ahmed@example.com.2026-12-19T23-10-00': _held(
      1,
      3,
      ops: 1,
    ),
    'money-tracker.stash.v1.someone@example.com.2026-12-19T23-20-00': _held(
      4,
      9,
    ),
  });
  final MoneyStore s = MoneyStore();
  await s.load();
  s.accountEmail = 'ahmed@example.com';
  s.uiLang = 'ar';
  s.lightTheme = false;
  s.data = MoneyData(
    settings: Settings(lang: 'ar', currency: 'EGP', name: 'أحمد'),
    accounts: <Account>[
      Account(
        id: 'a1',
        name: 'Cash',
        kind: 'cash',
        opening: 0,
        currency: 'EGP',
      ),
    ],
    categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[],
    entries: <Entry>[],
  );
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    tzdata.initializeTimeZones();
    await _loadFonts();
  });

  testWidgets('the restore card shows only this account\'s copy', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store();
    tester.view.physicalSize = const Size(390, 1600);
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
    await tester.ensureVisible(find.text(t.stashTitle));
    await tester.pump(const Duration(milliseconds: 200));

    // Two copies on the phone for this account, one card on the screen.
    expect(find.text(t.stashTitle), findsOneWidget);
    // This account's copy: 1 account, 3 movements, 1 waiting.
    expect(find.textContaining('١ حساب'), findsOneWidget);
    // The other account's copy (4 accounts) is nowhere on the screen.
    expect(find.textContaining('٤ حساب'), findsNothing);

    if (!_iconsLoaded) return;
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/settings_stash_ar.png'),
    );
  });
}
