/// Bills, period by period, for one bill that runs November 2026 to September
/// 2027 and falls due on the 1st - and the calendar its dates are picked with.
///
///   BILLS_CAPTURE=1 flutter test test/bills_period_capture_test.dart --update-goldens
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/format.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/bills_screen.dart';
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

MoneyData _data(String month) => MoneyData(
  settings: Settings(monthStart: 25),
  month: month,
  accounts: <Account>[Account(id: 'hsbc', name: 'HSBC', currency: 'EGP')],
  categories: <Category>[
    Category(id: 'home', en: 'Home', ar: 'البيت'),
    Category(id: 'bills', en: 'Bills', ar: 'فواتير', group: 'home'),
  ],
  budgets: <String, double>{},
  goals: <Goal>[],
  bills: <Bill>[
    Bill(
      id: 'rent',
      name: 'Rent',
      amount: 3000,
      day: 1,
      accountId: 'hsbc',
      categoryId: 'bills',
      startMonth: '2026-11',
      endMonth: '2027-09',
    ),
  ],
  entries: <Entry>[],
);

Future<void> _pump(
  WidgetTester tester,
  MoneyData data,
  String lang,
) async {
  tester.view.physicalSize = const Size(364, 1100);
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(bottom: 34);
  tester.view.viewPadding = const FakeViewPadding(bottom: 34);
  addTearDown(tester.view.reset);

  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore store = MoneyStore();
  await store.load();
  store.uiLang = lang;
  store.data = data;
  final MoneyStrings t = MoneyStrings(lang);

  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    MaterialApp(
      // The app's own theme, as main.dart builds it: Material's dialogs - the
      // date picker included - take their colours from here, and a bare
      // MaterialApp drew them light over the dark sheet.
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
          body: BillsScreen(store: store),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(_fonts);

  const List<(String, String)> periods = <(String, String)>[
    ('2026-11', 'p1'),
    ('2026-12', 'p2'),
    ('2027-03', 'p3'),
    ('2027-09', 'p4'),
    ('2027-10', 'p5'),
  ];

  for (final (String month, String tag) in periods) {
    testWidgets(
      'the bills screen, $month',
      skip: Platform.environment['BILLS_CAPTURE'] != '1',
      (WidgetTester tester) async {
        await _pump(tester, _data(month), 'en');
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/bills_${tag}_en.png'),
        );
      },
    );
  }

  testWidgets(
    'the bill sheet opens the calendar for its dates',
    skip: Platform.environment['BILLS_CAPTURE'] != '1',
    (WidgetTester tester) async {
      await _pump(tester, _data('2026-11'), 'en');
      final MoneyStrings t = MoneyStrings('en');
      await tester.tap(find.text(t.addBill).first);
      await tester.pumpAndSettle();
      // The tile's own value, which is the part that opens it: the label above
      // it is not the tap target.
      await tester.tap(find.text('November 2026').first);
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/bill_dates_en.png'),
      );
    },
  );
}
