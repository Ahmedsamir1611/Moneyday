/// The Account balances block on Home, measured at his phone's width.
///
/// From his phone: the section's header reaches the card edges but the donut
/// and the four legend rows are inset, leaving a dead column on the right under
/// the amounts and percentages. This renders Home at 364 in both themes, prints
/// the rectangles it actually drew, and writes the goldens.
///
///   BALANCES_CAPTURE=1 flutter test test/balances_width_test.dart --update-goldens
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

/// His four accounts, in the amounts his screenshot shows.
Future<MoneyStore> _store(String lang, {required bool light}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  s.uiLang = lang;
  s.lightTheme = light;
  const String month = '2026-12';
  s.data = MoneyData(
    settings: Settings(lang: lang, currency: 'EGP', name: 'Ahmed', monthStart: 25),
    accounts: <Account>[
      Account(id: 'qnb', name: 'QNB', opening: 1712.56, currency: 'EGP', kind: 'bank'),
      Account(id: 'cash', name: 'Cash', opening: 315, currency: 'EGP', kind: 'cash'),
      Account(id: 'hsbc', name: 'HSBC', opening: 0.91, currency: 'EGP', kind: 'bank'),
      Account(id: 'telda', name: 'Telda', opening: 0.87, currency: 'EGP', kind: 'bank'),
    ],
    categories: <Category>[
      Category(id: 'food', en: 'Food', ar: 'الأكل'),
      Category(id: 'home', en: 'Home', ar: 'البيت'),
    ],
    budgets: <String, double>{'food': 3000},
    goals: <Goal>[Goal(id: 'g1', name: 'Laptop', saved: 4000, target: 20000)],
    bills: <Bill>[
      Bill(id: 'rent', name: 'Rent', amount: 3000, day: 1, categoryId: 'home', accountId: 'qnb'),
    ],
    // No movements: the balances are the openings, exactly the four figures in
    // his screenshot, so the percentages are the ones he saw.
    entries: <Entry>[],
    month: month,
  );
  return s;
}

Future<void> _pump(WidgetTester tester, MoneyStore store, String lang, bool light) async {
  tester.view.physicalSize = const Size(364, 1500);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final Palette p = light ? Palette.light : Palette.dark;
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: MoneyScope(
        palette: p,
        strings: MoneyStrings(lang),
        rtl: lang == 'ar',
        store: store,
        child: Directionality(
          textDirection: lang == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          child: Scaffold(
            backgroundColor: p.canvas,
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
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_fonts);

  for (final (String lang, bool light) in <(String, bool)>[
    ('en', true),
    ('en', false),
  ]) {
    testWidgets(
      'account balances on Home, $lang ${light ? 'light' : 'dark'}',
      skip: Platform.environment['BALANCES_CAPTURE'] != '1',
      (WidgetTester tester) async {
        final MoneyStore store = await _store(lang, light: light);
        await _pump(tester, store, lang, light);

        void show(String what, Finder f) {
          final int n = f.evaluate().length;
          if (n == 0) {
            // ignore: avoid_print
            print('RECT $what: not found');
            return;
          }
          final Rect r = tester.getRect(f.first);
          // ignore: avoid_print
          print('RECT $what: ${r.left.toStringAsFixed(1)}..${r.right.toStringAsFixed(1)} '
              'w=${r.width.toStringAsFixed(1)}');
        }

        show('section label', find.text(lang == 'ar' ? 'أرصدة الحسابات' : 'ACCOUNT BALANCES'));
        show('trailing link', find.text(lang == 'ar' ? 'الحسابات' : 'Accounts'));
        show('legend QNB', find.text('QNB'));
        show('legend amount 1,712.56', find.text('1,712.56'));
        show('legend 84%', find.text('84%'));
        show('total 2,029.34', find.text('2,029.34'));
        show('goal label', find.text((lang == 'ar' ? 'الهدف' : 'GOAL')));
        show('budget label', find.text((lang == 'ar' ? 'الميزانية' : 'BUDGETS')));

        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/home_balances_${lang}_${light ? 'light' : 'dark'}.png'),
        );
      },
    );
  }
}
