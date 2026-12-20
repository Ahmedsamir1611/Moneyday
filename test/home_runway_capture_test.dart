/// The runway card on Home, in both languages, drawn from a cycle that is
/// running short. The Arabic frame is the one that matters for direction: the
/// bar has to run right to left like every other bar in the app.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/period.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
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


Future<MoneyStore> _store(String lang) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  s.uiLang = lang;
  s.lightTheme = false;
  final DateTime now = DateTime.now();
  String ymd(int daysAgo) {
    final DateTime d = now.subtract(Duration(days: daysAgo));
    return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }
  final String cycle = periodKeyOf(
    DateTime(now.year, now.month, now.day - 19),
    1,
  );
  s.data = MoneyData(
    settings: Settings(lang: lang, currency: 'EGP', name: 'Ahmed', monthStart: 1),
    accounts: <Account>[
      Account(id: 'a1', name: 'Cash', kind: 'cash', opening: 1000),
    ],
    categories: <Category>[
      Category(id: 'food', en: 'Food', ar: 'الأكل'),
      Category(id: 'taxi', en: 'Transport', ar: 'مواصلات'),
    ],
    budgets: <String, double>{'food': 300, 'taxi': 200},
    goals: <Goal>[],
    bills: <Bill>[],
    entries: <Entry>[
      for (int i = 1; i <= 6; i++)
        Entry(
          id: 'r$i',
          date: ymd(i),
          amount: 90,
          type: 'out',
          categoryId: i.isEven ? 'taxi' : 'food',
          accountId: 'a1',
          merchant: i.isEven ? 'Uber' : 'Carrefour',
          month: cycle,
        ),
    ],
    month: cycle,
  );
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadFonts);

  for (final String lang in <String>['en', 'ar']) {
    testWidgets(
      'the runway card, $lang',
      // The card carries today's date, so a stored picture is wrong by the next
      // morning and the suite would go red for the calendar instead of for the
      // app. Regenerate when it is worth looking at:
      //   HOME_CAPTURE=1 flutter test test/home_runway_capture_test.dart --update-goldens
      skip: Platform.environment['HOME_CAPTURE'] != '1',
      (WidgetTester tester) async {
      final MoneyStore store = await _store(lang);
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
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
              child: HomeScreenB(
                store: store,
                onOpenActivity: () {},
                onSelectTab: (int _) {},
              ),
            ),
          ),
        ),
      );
      for (int i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      final MoneyStrings t = MoneyStrings(lang);
      expect(find.text(t.insights.toUpperCase()), findsOneWidget);
      // The card is there because the forecast could be made, and it says the
      // forecast: a date, not a savings rate.
      expect(
        find.textContaining(lang == 'ar' ? 'هتكفي' : 'Lasts until').evaluate().length +
            find.textContaining(lang == 'ar' ? 'هتخلص' : 'Runs out').evaluate().length,
        1,
      );
      expect(find.text(t.anSavings.toUpperCase()), findsNothing);
      if (!_iconsLoaded) return;
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/home_runway_$lang.png'),
      );
      },
    );
  }
}
