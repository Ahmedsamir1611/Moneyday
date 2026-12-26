/// A signed-in screen, captured so two commits can be compared pixel for pixel.
///
///   SIGNED_IN_CAPTURE=1 flutter test test/signed_in_capture_test.dart --update-goldens
///
/// It deliberately uses nothing from trial mode: the point is to render the
/// signed-in path identically before and after the trial work, and diff the
/// images.
library;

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
import 'package:moneyday/screens/home_screen_b.dart';
import 'package:moneyday/shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  for (final String icons in <String>[
    '/tmp/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ]) {
    if (File(icons).existsSync()) {
      final FontLoader loader = FontLoader('MaterialIcons')
        ..addFont(
          File(icons).readAsBytes().then(
            (List<int> b) => ByteData.view(Uint8List.fromList(b).buffer),
          ),
        );
      await loader.load();
      break;
    }
  }
  for (final MapEntry<String, List<String>> e in faces.entries) {
    final FontLoader loader = FontLoader(e.key);
    for (final String file in e.value) {
      loader.addFont(rootBundle.load(file));
    }
    await loader.load();
  }
}

MoneyData _data() => MoneyData(
  settings: Settings(monthStart: 1),
  month: '2026-12',
  accounts: <Account>[
    Account(
      id: 'hsbc',
      name: 'HSBC',
      currency: 'EGP',
      kind: 'bank',
      opening: 1000,
    ),
    Account(id: 'cash', name: 'Cash', currency: 'EGP', kind: 'cash', opening: 250),
  ],
  categories: <Category>[
    Category(id: 'food', en: 'Food', ar: 'الأكل'),
    Category(id: 'groceries', en: 'Groceries', ar: 'بقالة', group: 'food'),
    Category(id: 'transport', en: 'Transport', ar: 'مواصلات'),
  ],
  budgets: <String, double>{'groceries': 300},
  goals: <Goal>[],
  bills: <Bill>[],
  entries: <Entry>[
    Entry(
      id: 'e1',
      date: '20261203',
      amount: 120.5,
      type: 'out',
      categoryId: 'groceries',
      accountId: 'hsbc',
      merchant: 'Metro',
      description: '',
      month: '2026-12',
      time: '12:10',
    ),
    Entry(
      id: 'e2',
      date: '20261205',
      amount: 900,
      type: 'in',
      categoryId: 'food',
      accountId: 'cash',
      merchant: 'Client',
      description: '',
      month: '2026-12',
      time: '09:00',
    ),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_fonts);

  for (final String lang in <String>['en', 'ar']) {
    testWidgets('the shell, signed in, $lang', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(364, 800);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 26, bottom: 34);
      tester.view.viewPadding = const FakeViewPadding(top: 26, bottom: 34);
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues(<String, Object>{});
      final MoneyStore store = MoneyStore();
      await store.load();
      store.uiLang = lang;
      store.data = _data();
      store.loaded = true;
      final MoneyStrings t = MoneyStrings(lang);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            useMaterial3: true,
            fontFamily: kFont,
            scaffoldBackgroundColor: Colors.transparent,
            colorScheme: ColorScheme.fromSeed(
              seedColor: kAccent,
              brightness: Brightness.dark,
            ),
          ),
          home: MoneyScope(
            palette: Palette.dark,
            strings: t,
            rtl: t.ar,
            store: store,
            child: Shell(store: store, palette: Palette.dark, strings: t),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/signed_in_shell_$lang.png'),
      );
    }, skip: Platform.environment['SIGNED_IN_CAPTURE'] != '1');


    testWidgets('home, signed in, $lang', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(364, 1000);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 26, bottom: 34);
      tester.view.viewPadding = const FakeViewPadding(top: 26, bottom: 34);
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues(<String, Object>{});
      final MoneyStore store = MoneyStore();
      await store.load();
      store.uiLang = lang;
      store.data = _data();
      final MoneyStrings t = MoneyStrings(lang);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            useMaterial3: true,
            fontFamily: kFont,
            scaffoldBackgroundColor: Colors.transparent,
            colorScheme: ColorScheme.fromSeed(
              seedColor: kAccent,
              brightness: Brightness.dark,
            ),
          ),
          home: MoneyScope(
            palette: Palette.dark,
            strings: t,
            rtl: t.ar,
            store: store,
            child: Scaffold(
              backgroundColor: Palette.dark.canvas,
              body: HomeScreenB(
                store: store,
                onOpenActivity: () {},
                onSelectTab: (int i) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/signed_in_home_$lang.png'),
      );
    }, skip: Platform.environment['SIGNED_IN_CAPTURE'] != '1');
  }
}
