/// The web build, rendered at the widths and in the languages and themes it
/// ships in. Every case is a real pump of the real shell with fixture data, so
/// an overflow at any width fails the test rather than being found by eye.
///
///   WEB_CAPTURE=1 flutter test test/web_capture_test.dart --update-goldens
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
import 'package:moneyday/web/web_shell.dart';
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

/// The same shape he runs on: two pounds accounts and a dollar wallet, three
/// main categories with money in them, three budgets - one of them past its
/// limit - and three bills inside the next fortnight.
MoneyData _data() => MoneyData(
  settings: Settings(monthStart: 1),
  month: '2026-12',
  accounts: <Account>[
    Account(id: 'hsbc', name: 'HSBC', currency: 'EGP', kind: 'bank', opening: 1000),
    Account(id: 'cash', name: 'Cash', currency: 'EGP', kind: 'cash', opening: 250),
    Account(
      id: 'usd',
      name: 'Dollar wallet',
      currency: 'USD',
      kind: 'wallet',
      opening: 100,
    ),
  ],
  categories: <Category>[
    Category(id: 'food', en: 'Food', ar: 'الأكل'),
    Category(id: 'groceries', en: 'Groceries', ar: 'بقالة', group: 'food'),
    Category(id: 'money', en: 'Money and banks', ar: 'فلوس وبنوك'),
    Category(id: 'fees', en: 'Fees', ar: 'مصاريف بنك', group: 'money'),
    Category(id: 'transport', en: 'Transport', ar: 'مواصلات'),
    Category(id: 'taxi', en: 'Taxi', ar: 'تاكسي', group: 'transport'),
  ],
  budgets: <String, double>{'groceries': 300, 'taxi': 50, 'fees': 150},
  goals: <Goal>[],
  bills: <Bill>[
    Bill(
      id: 'rent',
      name: 'Rent',
      amount: 3000,
      day: 1,
      accountId: 'hsbc',
      categoryId: 'money',
      startMonth: '2026-01',
    ),
    Bill(
      id: 'net',
      name: 'Internet',
      amount: 450,
      day: 26,
      accountId: 'hsbc',
      categoryId: 'money',
      sub: true,
      startMonth: '2026-01',
    ),
    Bill(
      id: 'mobile',
      name: 'Mobile',
      amount: 220,
      day: 31,
      accountId: 'cash',
      categoryId: 'money',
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
      date: '2026-12-08',
      amount: 70.50,
      type: 'out',
      categoryId: 'fees',
      accountId: 'hsbc',
      month: '2026-12',
      merchant: 'Bank fee',
    ),
    Entry(
      id: 'e3',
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

Future<MoneyStore> _store(String lang, bool light) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore store = MoneyStore();
  await store.load();
  store.uiLang = lang;
  store.lightTheme = light;
  store.data = _data();
  return store;
}

Future<void> _pump(
  WidgetTester tester,
  MoneyStore store,
  Size size, {
  bool hidden = false,
  int tab = 0,
}) async {
  FiguresPrivacy.setForTest(hidden);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding();
  tester.view.viewPadding = const FakeViewPadding();
  addTearDown(tester.view.reset);

  final MoneyStrings t = MoneyStrings(store.uiLang);
  final Palette p = store.lightTheme ? Palette.light : Palette.dark;
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: kFont,
        scaffoldBackgroundColor: Colors.transparent,
        colorScheme: ColorScheme.fromSeed(
          seedColor: kAccent,
          brightness: store.lightTheme ? Brightness.light : Brightness.dark,
        ),
      ),
      home: MoneyScope(
        palette: p,
        strings: t,
        rtl: t.ar,
        store: store,
        child: MediaQuery(
          data: MediaQueryData(size: size),
          child: WebShell(store: store, initialTab: tab),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(_fonts);

  const List<(double, double, String)> sizes = <(double, double, String)>[
    (1440, 1000, '1440'),
    (1280, 900, '1280'),
    (900, 900, '900'),
    (768, 1024, '768'),
    (364, 900, '364'),
  ];
  const List<String> langs = <String>['en', 'ar'];
  const List<bool> lights = <bool>[false, true];

  for (final (double w, double h, String tag) in sizes) {
    for (final String lang in langs) {
      for (final bool light in lights) {
        testWidgets('the web shell at $tag $lang ${light ? 'light' : 'dark'}', (
          WidgetTester tester,
        ) async {
          final MoneyStore store = await _store(lang, light);
          await _pump(tester, store, Size(w, h));
          addTearDown(() => FiguresPrivacy.setForTest(false));
          // Nothing overflows at any width: the pump itself throws when it does.
          expect(tester.takeException(), isNull);
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile(
              'goldens/web_home_${tag}_${lang}_${light ? 'light' : 'dark'}.png',
            ),
          );
        }, skip: Platform.environment['WEB_CAPTURE'] != '1');
      }
    }
  }

  // The eye, at the three widths he will look at: the same screen with the
  // figures showing and with every figure masked.
  for (final (double w, double h, String tag) in <(double, double, String)>[
    (1440, 1000, '1440'),
    (1280, 900, '1280'),
    (364, 900, '364'),
  ]) {
    for (final String lang in langs) {
      for (final bool hidden in <bool>[false, true]) {
        testWidgets(
          'the web shell at $tag $lang ${hidden ? 'masked' : 'shown'}',
          (WidgetTester tester) async {
            final MoneyStore store = await _store(lang, false);
            await _pump(tester, store, Size(w, h), hidden: hidden);
            addTearDown(() => FiguresPrivacy.setForTest(false));
            expect(tester.takeException(), isNull);
            await expectLater(
              find.byType(MaterialApp),
              matchesGoldenFile(
                'goldens/web_eye_${tag}_${lang}_${hidden ? 'hidden' : 'shown'}.png',
              ),
            );
          },
          skip: Platform.environment['WEB_CAPTURE'] != '1',
        );
      }
    }
  }

  // Every screen, at the widths it has to survive, in both languages: an
  // overflow anywhere fails the test rather than being found by eye.
  for (final int tab in <int>[1, 2, 3, 4, 5]) {
    for (final (double w, double h, String tag) in <(double, double, String)>[
      (1440, 1000, '1440'),
      (900, 900, '900'),
      (364, 900, '364'),
    ]) {
      for (final String lang in langs) {
        testWidgets('screen $tab at $tag $lang', (WidgetTester tester) async {
          final MoneyStore store = await _store(lang, false);
          await _pump(tester, store, Size(w, h), tab: tab);
          expect(tester.takeException(), isNull);
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('goldens/web_tab${tab}_${tag}_$lang.png'),
          );
        }, skip: Platform.environment['WEB_CAPTURE'] != '1');
      }
    }
  }

  // A sheet on a desk keeps a reading width instead of running edge to edge.
  testWidgets('the bill sheet at 1440', (WidgetTester tester) async {
    final MoneyStore store = await _store('en', false);
    await _pump(tester, store, const Size(1440, 1000), tab: 3);
    await tester.tap(find.text(MoneyStrings('en').addBill).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/web_sheet_bill_1440.png'),
    );
  }, skip: Platform.environment['WEB_CAPTURE'] != '1');
}
