/// "Where it went" with three groups in one bar, in his own figures: Food 100,
/// Money and banks 70.50, Transport 60.
///
/// The defect: two of the three slices were the same orange, so the bar read as
/// two colours instead of three. The rows under it take their colour from the
/// same map, so a slice and its row can never disagree.
///   COLORS_CAPTURE=1 flutter test test/category_colors_capture_test.dart --update-goldens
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

/// His month, with the three groups he sent.
Future<MoneyStore> _store(String lang) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  s.uiLang = lang;
  s.lightTheme = false;
  const String month = '2026-12';
  s.data = MoneyData(
    settings: Settings(
      lang: lang,
      currency: 'EGP',
      name: 'Ahmed',
      monthStart: 1,
    ),
    accounts: <Account>[
      Account(id: 'a1', name: 'HSBC', opening: 1000, currency: 'EGP'),
    ],
    categories: <Category>[
      Category(id: 'food', en: 'Food', ar: 'الأكل'),
      Category(id: 'money', en: 'Money and banks', ar: 'فلوس وبنوك'),
      Category(id: 'transport', en: 'Transport', ar: 'مواصلات'),
    ],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[],
    entries: <Entry>[
      Entry(
        id: 'e1',
        date: '2026-12-03',
        amount: 100,
        type: 'out',
        categoryId: 'food',
        accountId: 'a1',
        merchant: 'Carrefour',
        month: month,
      ),
      Entry(
        id: 'e2',
        date: '2026-12-08',
        amount: 70.50,
        type: 'out',
        categoryId: 'money',
        accountId: 'a1',
        merchant: 'Bank fee',
        month: month,
      ),
      Entry(
        id: 'e3',
        date: '2026-12-12',
        amount: 60,
        type: 'out',
        categoryId: 'transport',
        accountId: 'a1',
        merchant: 'Uber',
        month: month,
      ),
    ],
    month: month,
  );
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_fonts);

  for (final String lang in <String>['en', 'ar']) {
    testWidgets(
      'where it went, three groups, $lang',
      skip: Platform.environment['COLORS_CAPTURE'] != '1',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(364, 1400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final MoneyStore store = await _store(lang);
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            home: MoneyScope(
              palette: Palette.dark,
              strings: MoneyStrings(lang),
              rtl: lang == 'ar',
              store: store,
              child: Directionality(
                textDirection: lang == 'ar'
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                child: Scaffold(
                  backgroundColor: Palette.dark.canvas,
                  body: HomeScreenB(
                    store: store,
                    onOpenActivity: () {},
                    onSelectTab: (int _) {},
                  ),
                ),
              ),
            ),
          ),
        );
        for (int i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/where_went_$lang.png'),
        );
      },
    );
  }
}
