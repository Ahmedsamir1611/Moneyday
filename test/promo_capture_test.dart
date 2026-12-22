/// Six phone-sized pictures of the app for the promo video.
///
/// Throwaway: this renders the real shell at 390 x 844 with seeded demo data so
/// the video has real screens without a session and without his numbers. It
/// changes nothing that ships.
///
///   PROMO_CAPTURE=1 flutter test test/promo_capture_test.dart --update-goldens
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

Entry _out(
  String id,
  String date,
  double amount,
  String category,
  String account,
  String merchant,
) => Entry(
  id: id,
  date: date,
  amount: amount,
  type: 'out',
  categoryId: category,
  accountId: account,
  month: '2026-12',
  merchant: merchant,
);

/// Four accounts, three weeks of a month, four budgets with money in them and
/// one bill still to come - illustrative numbers, nothing of his.
MoneyData _promo() => MoneyData(
  settings: Settings(monthStart: 1, currency: 'EGP', lang: 'en', theme: 'dark'),
  month: '2026-12',
  accounts: <Account>[
    Account(
      id: 'current',
      name: 'Current account',
      currency: 'EGP',
      kind: 'bank',
      opening: 24000,
    ),
    Account(
      id: 'savings',
      name: 'Savings',
      currency: 'EGP',
      kind: 'bank',
      opening: 48000,
    ),
    Account(
      id: 'card',
      name: 'Visa card',
      currency: 'EGP',
      kind: 'card',
      limit: 30000,
      graceDays: 55,
    ),
    Account(
      id: 'wallet',
      name: 'Mobile wallet',
      currency: 'EGP',
      kind: 'wallet',
      opening: 1500,
    ),
  ],
  categories: <Category>[
    Category(id: 'income', en: 'Income', ar: 'الدخل', icon: 'wallet'),
    Category(id: 'food', en: 'Food', ar: 'الأكل', icon: 'restaurant'),
    Category(id: 'groceries', en: 'Groceries', ar: 'بقالة', group: 'food', icon: 'cart'),
    Category(id: 'dining', en: 'Dining out', ar: 'أكل برة', group: 'food', icon: 'flame'),
    Category(id: 'transport', en: 'Transport', ar: 'مواصلات', icon: 'car'),
    Category(id: 'ride', en: 'Rides', ar: 'مشاوير', group: 'transport', icon: 'car'),
    Category(id: 'home', en: 'Home', ar: 'البيت', icon: 'home'),
    Category(id: 'bills', en: 'Bills', ar: 'فواتير', group: 'home', icon: 'receipt'),
    Category(id: 'shopping', en: 'Shopping', ar: 'تسوّق', icon: 'bag'),
    Category(id: 'health', en: 'Health', ar: 'صحة', icon: 'heart'),
    Category(id: 'fun', en: 'Fun', ar: 'ترفيه', icon: 'spark'),
    Category(id: 'subs', en: 'Subscriptions', ar: 'اشتراكات', group: 'fun', icon: 'play'),
  ],
  budgets: <String, double>{
    'groceries': 3500,
    'dining': 1400,
    'ride': 700,
    'shopping': 2800,
  },
  goals: <Goal>[],
  bills: <Bill>[
    Bill(
      id: 'internet',
      name: 'Internet',
      amount: 450,
      day: 26,
      accountId: 'current',
      categoryId: 'bills',
      startMonth: '2026-01',
    ),
  ],
  entries: <Entry>[
    Entry(
      id: 'p01',
      date: '2026-12-01',
      amount: 18000,
      type: 'in',
      categoryId: 'income',
      accountId: 'current',
      month: '2026-12',
      merchant: 'Salary',
    ),
    _out('p02', '2026-12-02', 640, 'groceries', 'current', 'Carrefour'),
    _out('p03', '2026-12-03', 92, 'ride', 'current', 'Uber'),
    _out('p04', '2026-12-04', 285, 'dining', 'card', 'Zooba'),
    _out('p05', '2026-12-05', 640, 'bills', 'current', 'Vodafone'),
    _out('p06', '2026-12-07', 415, 'groceries', 'current', 'Metro'),
    _out('p07', '2026-12-08', 165, 'subs', 'card', 'Netflix'),
    _out('p08', '2026-12-09', 145, 'dining', 'card', 'Starbucks'),
    _out('p09', '2026-12-10', 1250, 'shopping', 'card', 'Amazon'),
    _out('p10', '2026-12-11', 78, 'ride', 'current', 'Uber'),
    _out('p11', '2026-12-12', 260, 'health', 'current', 'Seif pharmacy'),
    _out('p12', '2026-12-13', 388, 'groceries', 'current', 'Seoudi'),
    Entry(
      id: 'p13',
      date: '2026-12-15',
      amount: 3000,
      type: 'xfer',
      accountId: 'current',
      toAccountId: 'savings',
      month: '2026-12',
    ),
    _out('p14', '2026-12-16', 320, 'dining', 'current', 'Abou Tarek'),
    _out('p15', '2026-12-17', 430, 'shopping', 'card', 'H&M'),
    _out('p16', '2026-12-18', 110, 'ride', 'card', 'Uber'),
    _out('p17', '2026-12-19', 510, 'groceries', 'current', 'Carrefour'),
    _out('p18', '2026-12-20', 240, 'dining', 'wallet', 'Talabat'),
    _out('p19', '2026-12-21', 150, 'bills', 'wallet', 'Vodafone top-up'),
  ],
);

Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore store = MoneyStore();
  await store.load();
  store.uiLang = 'en';
  store.lightTheme = false;
  store.data = _promo();
  return store;
}

Future<void> _pump(
  WidgetTester tester,
  MoneyStore store, {
  int tab = 0,
}) async {
  FiguresPrivacy.setForTest(false);
  const Size size = Size(390, 844);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(top: 24);
  tester.view.viewPadding = const FakeViewPadding(top: 24);
  addTearDown(tester.view.reset);

  final MoneyStrings t = MoneyStrings(store.uiLang);
  final Palette p = store.lightTheme ? Palette.light : Palette.dark;
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: kFont,
        scaffoldBackgroundColor: Colors.transparent,
        colorScheme: ColorScheme.fromSeed(
          seedColor: kAccent,
          brightness: Brightness.dark,
        ),
      ),
      home: MediaQuery(
        data: const MediaQueryData(size: size),
        child: Shell(
          store: store,
          palette: p,
          strings: t,
          initialTab: tab,
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 900));
  // The brand tile is an image: a frame taken before it decodes draws an empty
  // square, which is a capture artefact rather than anything the app does.
  await tester.runAsync(() async {
    await precacheImage(
      const AssetImage('assets/brand/app_icon.png'),
      tester.element(find.byType(Shell)),
    );
  });
  await tester.pump(const Duration(milliseconds: 400));
  // The shell asks for the identity once more after 1.5s; a frame past it keeps
  // the test free of a pending timer and the picture is settled when it is taken.
  await tester.pump(const Duration(milliseconds: 1600));
  await tester.pump(const Duration(milliseconds: 200));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(_fonts);

  const Map<String, int> shots = <String, int>{
    'promo_1_home': 0,
    'promo_3_budgets': 4,
    'promo_4_analysis': 2,
    'promo_5_accounts': 5,
    'promo_6_activity': 1,
  };

  for (final MapEntry<String, int> shot in shots.entries) {
    testWidgets(shot.key, (WidgetTester tester) async {
      final MoneyStore store = await _store();
      await _pump(tester, store, tab: shot.value);
      addTearDown(() => FiguresPrivacy.setForTest(false));
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/${shot.key}.png'),
      );
    }, skip: Platform.environment['PROMO_CAPTURE'] != '1');
  }

  testWidgets('promo_1b_home_scrolled', (WidgetTester tester) async {
    final MoneyStore store = await _store();
    await _pump(tester, store);
    addTearDown(() => FiguresPrivacy.setForTest(false));
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -230));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/promo_1b_home_scrolled.png'),
    );
  }, skip: Platform.environment['PROMO_CAPTURE'] != '1');

  testWidgets('promo_1c_home_coming_up', (WidgetTester tester) async {
    final MoneyStore store = await _store();
    await _pump(tester, store);
    addTearDown(() => FiguresPrivacy.setForTest(false));
    await tester.dragUntilVisible(
      find.textContaining('COMING UP').first,
      find.byType(Scrollable).first,
      const Offset(0, -160),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/promo_1c_home_coming_up.png'),
    );
  }, skip: Platform.environment['PROMO_CAPTURE'] != '1');

  testWidgets('promo_2_entry', (WidgetTester tester) async {
    final MoneyStore store = await _store();
    await _pump(tester, store);
    addTearDown(() => FiguresPrivacy.setForTest(false));
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 400));
    // A real entry rather than an empty form: an amount typed on the keypad,
    // a category, and a merchant.
    await tester.tap(find.text('0').first);
    await tester.pump(const Duration(milliseconds: 400));
    for (final String digit in <String>['4', '5', '0']) {
      await tester.tap(find.text(digit).last);
      await tester.pump(const Duration(milliseconds: 120));
    }
    await tester.tap(find.text('450').first);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Choose a category'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Food').last);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Groceries').last);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(find.byType(TextField).first, 'Carrefour');
    await tester.pump(const Duration(milliseconds: 300));
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/promo_2_entry.png'),
    );
  }, skip: Platform.environment['PROMO_CAPTURE'] != '1');
}
