/// The eye in the app: Home at phone width with the figures showing and with
/// every figure masked, in both languages.
///
///   PRIVACY_CAPTURE=1 flutter test test/app_privacy_capture_test.dart --update-goldens
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/privacy.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/home_screen_b.dart';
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

MoneyData _data() => MoneyData(
  settings: Settings(monthStart: 1),
  month: '2026-12',
  accounts: <Account>[
    Account(id: 'hsbc', name: 'HSBC', currency: 'EGP', kind: 'bank', opening: 1000),
    Account(id: 'cash', name: 'Cash', currency: 'EGP', kind: 'cash', opening: 250),
  ],
  categories: <Category>[
    Category(id: 'food', en: 'Food', ar: 'الأكل'),
    Category(id: 'groceries', en: 'Groceries', ar: 'بقالة', group: 'food'),
    Category(id: 'transport', en: 'Transport', ar: 'مواصلات'),
    Category(id: 'taxi', en: 'Taxi', ar: 'تاكسي', group: 'transport'),
  ],
  budgets: <String, double>{'groceries': 300, 'taxi': 50},
  goals: <Goal>[],
  bills: <Bill>[
    Bill(
      id: 'rent',
      name: 'Rent',
      amount: 3000,
      day: 1,
      accountId: 'hsbc',
      categoryId: 'food',
      startMonth: '2026-01',
    ),
  ],
  entries: <Entry>[
    Entry(
      id: 'e1',
      date: '2026-12-03',
      amount: 100,
      type: 'out',
      categoryId: 'groceries',
      accountId: 'hsbc',
      month: '2026-12',
      merchant: 'Metro',
    ),
    Entry(
      id: 'e2',
      date: '2026-12-14',
      amount: 60,
      type: 'out',
      categoryId: 'taxi',
      accountId: 'cash',
      month: '2026-12',
      merchant: 'Uber',
    ),
  ],
);

Future<void> _pump(
  WidgetTester tester,
  String lang,
  bool hidden,
) async {
  tester.view.physicalSize = const Size(364, 1000);
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(bottom: 34);
  tester.view.viewPadding = const FakeViewPadding(bottom: 34);
  addTearDown(tester.view.reset);
  addTearDown(() => FiguresPrivacy.setForTest(false));

  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore store = MoneyStore();
  await store.load();
  store.uiLang = lang;
  store.data = _data();
  FiguresPrivacy.setForTest(hidden);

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
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(_fonts);

  for (final String lang in <String>['en', 'ar']) {
    for (final bool hidden in <bool>[false, true]) {
      testWidgets('the app home, $lang, ${hidden ? 'masked' : 'shown'}', (
        WidgetTester tester,
      ) async {
        await _pump(tester, lang, hidden);
        expect(tester.takeException(), isNull);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile(
            'goldens/app_eye_${lang}_${hidden ? 'hidden' : 'shown'}.png',
          ),
        );
      }, skip: Platform.environment['PRIVACY_CAPTURE'] != '1');
    }
  }
}
