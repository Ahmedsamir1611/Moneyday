/// The bottom dock on a short page and a long one, light and dark: the pill has
/// to float on the page with nothing painted behind it.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/shell.dart';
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

/// A store with a month of entries, so the page is long, or a single entry, so
/// it is short.
Future<MoneyStore> _store({required bool long}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  s.uiLang = 'en';
  final List<Entry> entries = <Entry>[
    for (int i = 1; i <= (long ? 18 : 1); i++)
      Entry(
        id: 'e$i',
        date: '2026-12-${i.toString().padLeft(2, '0')}',
        amount: 40.0 + i * 12.5,
        type: 'out',
        categoryId: 'food',
        accountId: 'a1',
        merchant: 'Groceries $i',
        time: '13:${(i * 3 % 60).toString().padLeft(2, '0')}',
        month: '2026-12',
      ),
  ];
  s.data = MoneyData(
    settings: Settings(lang: 'en', currency: 'EGP'),
    accounts: <Account>[
      Account(id: 'a1', name: 'Cash', kind: 'cash', opening: 5000),
      Account(id: 'a2', name: 'CIB', kind: 'bank', opening: 12400),
    ],
    categories: <Category>[
      Category(id: 'food', en: 'Food', ar: 'أكل'),
      Category(id: 'groc', en: 'Groceries', ar: 'بقالة', group: 'food'),
    ],
    month: '2026-12',
    budgets: <String, double>{'food': 2000},
    goals: <Goal>[],
    bills: <Bill>[],
    entries: entries,
  );
  return s;
}

Future<void> _shoot(
  WidgetTester tester, {
  required bool long,
  required bool light,
  required String file,
}) async {
  final MoneyStore store = await _store(long: long);
  store.lightTheme = light;
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  // His phone has a gesture band: the dock sits above it, and whatever paints
  // below the body is what he sees under the pill.
  tester.view.padding = const FakeViewPadding(bottom: 34);
  tester.view.viewPadding = const FakeViewPadding(bottom: 34);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Shell(
        store: store,
        palette: light ? Palette.light : Palette.dark,
        strings: const MoneyStrings('en'),
      ),
    ),
  );
  for (int i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  // Home only ever shows totals, so a long page is the Activity list: rows
  // that run past the fold and under the pill. That is the case where content,
  // not empty page, sits behind the bar.
  if (!long) {
    // Bills with nothing due: the page is shorter than the screen, which is
    // the case where a band behind the pill would show as an empty block.
    await tester.tap(find.byIcon(Icons.calendar_month_rounded));
    for (int i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
  if (long) {
    await tester.tap(find.byIcon(Icons.receipt_long_rounded));
    for (int i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // Mid-list, so rows cross the pill rather than stopping above it.
    await tester.drag(find.byType(ListView), const Offset(0, -170));
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
  if (!_iconsLoaded) return;
  await expectLater(find.byType(MaterialApp), matchesGoldenFile(file));
}

Future<void> _shootEnd(WidgetTester tester) async {
  final MoneyStore store = await _store(long: true);
  store.lightTheme = true;
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(bottom: 34);
  tester.view.viewPadding = const FakeViewPadding(bottom: 34);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Shell(
        store: store,
        palette: Palette.light,
        strings: const MoneyStrings('en'),
      ),
    ),
  );
  for (int i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.tap(find.byIcon(Icons.receipt_long_rounded));
  for (int i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  // All the way down: the last row has to come up clear of the pill.
  for (int d = 0; d < 3; d++) {
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  if (!_iconsLoaded) return;
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/dock_long_end_light.png'),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadFonts);

  testWidgets('short page, light', (WidgetTester tester) async {
    await _shoot(
      tester,
      long: false,
      light: true,
      file: 'goldens/dock_short_light.png',
    );
  });

  testWidgets('short page, dark', (WidgetTester tester) async {
    await _shoot(
      tester,
      long: false,
      light: false,
      file: 'goldens/dock_short_dark.png',
    );
  });

  testWidgets('long page, light', (WidgetTester tester) async {
    await _shoot(
      tester,
      long: true,
      light: true,
      file: 'goldens/dock_long_light.png',
    );
  });

  testWidgets('long page, end of the list', (WidgetTester tester) async {
    await _shootEnd(tester);
  });

  testWidgets('long page, dark', (WidgetTester tester) async {
    await _shoot(
      tester,
      long: true,
      light: false,
      file: 'goldens/dock_long_dark.png',
    );
  });
}
