/// Frame-by-frame recordings of the app in use, for the promo film.
///
/// Throwaway harness: it drives the real app with real taps and grabs every
/// rendered frame at a fixed 60fps step, so the motion is the app's own, not
/// stills joined together. Nothing here ships and no app code changes.
///
///   RECORD=home flutter test test/record_test.dart --update-goldens
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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
import 'package:timezone/data/latest.dart' as tzdata;

const Key kRecordKey = ValueKey<String>('recording');

Future<void> _fonts() async {
  const Map<String, List<String>> faces = <String, List<String>>{
    'Plex': <String>[
      'assets/fonts/IBMPlexSans-Regular.ttf',
      'assets/fonts/IBMPlexSans-Medium.ttf',
      'assets/fonts/IBMPlexSans-SemiBold.ttf',
      'assets/fonts/IBMPlexSans-Bold.ttf',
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
    Category(
      id: 'groceries',
      en: 'Groceries',
      ar: 'بقالة',
      group: 'food',
      icon: 'cart',
    ),
    Category(
      id: 'dining',
      en: 'Dining out',
      ar: 'أكل برة',
      group: 'food',
      icon: 'flame',
    ),
    Category(id: 'transport', en: 'Transport', ar: 'مواصلات', icon: 'car'),
    Category(
      id: 'ride',
      en: 'Rides',
      ar: 'مشاوير',
      group: 'transport',
      icon: 'car',
    ),
    Category(id: 'home', en: 'Home', ar: 'البيت', icon: 'home'),
    Category(
      id: 'bills',
      en: 'Bills',
      ar: 'فواتير',
      group: 'home',
      icon: 'receipt',
    ),
    Category(id: 'shopping', en: 'Shopping', ar: 'تسوّق', icon: 'bag'),
    Category(id: 'health', en: 'Health', ar: 'صحة', icon: 'heart'),
    Category(id: 'fun', en: 'Fun', ar: 'ترفيه', icon: 'spark'),
    Category(
      id: 'subs',
      en: 'Subscriptions',
      ar: 'اشتراكات',
      group: 'fun',
      icon: 'play',
    ),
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
    Bill(
      id: 'mobile',
      name: 'Mobile',
      amount: 220,
      day: 28,
      accountId: 'wallet',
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
    // Last month, so switching the month in Analysis lands on a month that has
    // its own numbers instead of an empty one. Its net is zero, so every
    // balance on every other clip is the same figure.
    Entry(
      id: 'n01',
      date: '2026-11-03',
      amount: 3000,
      type: 'in',
      categoryId: 'income',
      accountId: 'current',
      month: '2026-11',
      merchant: 'Freelance',
    ),
    Entry(
      id: 'n02',
      date: '2026-11-05',
      amount: 620,
      type: 'out',
      categoryId: 'groceries',
      accountId: 'current',
      month: '2026-11',
      merchant: 'Metro',
    ),
    Entry(
      id: 'n03',
      date: '2026-11-09',
      amount: 380,
      type: 'out',
      categoryId: 'dining',
      accountId: 'current',
      month: '2026-11',
      merchant: 'Zooba',
    ),
    Entry(
      id: 'n04',
      date: '2026-11-14',
      amount: 250,
      type: 'out',
      categoryId: 'ride',
      accountId: 'card',
      month: '2026-11',
      merchant: 'Uber',
    ),
    Entry(
      id: 'n05',
      date: '2026-11-22',
      amount: 1750,
      type: 'out',
      categoryId: 'shopping',
      accountId: 'card',
      month: '2026-11',
      merchant: 'Amazon',
    ),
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

/// Grabs every frame at a fixed 60fps step.
class _Rec {
  _Rec(this.tester, this.dir, {this.pixelRatio = 2});
  final WidgetTester tester;
  final String dir;
  final double pixelRatio;
  int _i = 0;
  int get frames => _i;

  Future<void> _grab() async {
    // Image encoding is real async work: inside the test's fake clock its
    // future never completes, so every grab runs on the real event loop.
    await tester.runAsync(() async {
      final RenderRepaintBoundary b = tester
          .renderObject<RenderRepaintBoundary>(find.byKey(kRecordKey));
      final ui.Image img = await b.toImage(pixelRatio: pixelRatio);
      final ByteData? d = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      File(
        '$dir/f${_i.toString().padLeft(5, '0')}.png',
      ).writeAsBytesSync(d!.buffer.asUint8List());
    });
    _i++;
  }

  Future<void> hold(int n) async {
    for (int k = 0; k < n; k++) {
      await tester.pump(const Duration(microseconds: 16667));
      await _grab();
    }
  }

  Future<void> tap(Finder f, {int after = 40}) async {
    await tester.tap(f);
    await hold(after);
  }

  /// A finger drag with real intermediate frames, so the list really scrolls.
  Future<void> scroll(Offset total, {int steps = 30, int settle = 30}) async {
    final Offset start = tester.getCenter(find.byKey(kRecordKey));
    final TestGesture g = await tester.startGesture(start);
    final Offset step = total / steps.toDouble();
    for (int k = 0; k < steps; k++) {
      await g.moveBy(step);
      await tester.pump(const Duration(microseconds: 16667));
      await _grab();
    }
    await g.up();
    await hold(settle);
  }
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
  final Palette p = Palette.dark;
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    // The boundary sits above the navigator, so a pushed page is recorded too.
    RepaintBoundary(
      key: kRecordKey,
      child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: kFont,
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
    ),
  );
  await tester.pump(const Duration(milliseconds: 900));
  await tester.runAsync(() async {
    await precacheImage(
      const AssetImage('assets/brand/app_icon.png'),
      tester.element(find.byType(Shell)),
    );
  });
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 1600));
  await tester.pump(const Duration(milliseconds: 200));
}

bool _want(String n) =>
    (Platform.environment['RECORD'] ?? '').split(',').contains(n);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    // The app initialises the timezone database at launch; Settings reads it.
    tzdata.initializeTimeZones();
    await _fonts();
  });

  const String root = '/downloads/rec';

  testWidgets('home scroll', (WidgetTester tester) async {
    final String dir = '$root/home';
    Directory(dir).createSync(recursive: true);
    final MoneyStore store = await _store();
    await _pump(tester, store);
    addTearDown(() => FiguresPrivacy.setForTest(false));
    final _Rec rec = _Rec(tester, dir);
    await rec.hold(40);
    await rec.scroll(const Offset(0, -280), steps: 34, settle: 12);
    await rec.hold(20);
    await rec.scroll(const Offset(0, -320), steps: 38, settle: 12);
    await rec.hold(20);
    await rec.scroll(const Offset(0, 480), steps: 52, settle: 20);
    await rec.hold(30);
    // ignore: avoid_print
    print('FRAMES home ${rec.frames}');
  }, skip: Platform.environment['RECORD'] != 'home');

  testWidgets('add an entry', (WidgetTester tester) async {
    final double pr =
        double.tryParse(Platform.environment['PR'] ?? '') ?? 2;
    final String dir = '$root/entry';
    Directory(dir).createSync(recursive: true);
    final MoneyStore store = await _store();
    await _pump(tester, store);
    addTearDown(() => FiguresPrivacy.setForTest(false));
    final _Rec rec = _Rec(tester, dir, pixelRatio: pr);
    await rec.hold(24);
    // The add button, the sheet coming up.
    await rec.tap(find.byIcon(Icons.add_rounded), after: 42);
    // The amount, typed on the keypad.
    await rec.tap(find.text('0').first, after: 20);
    for (final String digit in <String>['1', '2', '5', '0']) {
      await tester.tap(find.text(digit).last);
      await rec.hold(7);
    }
    await rec.hold(8);
    await rec.tap(find.text('1,250').first, after: 18);
    // The category, two levels.
    await rec.tap(find.text('Choose a category'), after: 30);
    await rec.tap(find.text('Food').last, after: 26);
    await rec.tap(find.text('Groceries').last, after: 26);
    // The merchant.
    await tester.enterText(find.byType(TextField).first, 'Carrefour');
    await rec.hold(14);
    FocusManager.instance.primaryFocus?.unfocus();
    await rec.hold(10);
    // Saved, and the row is at the top of Activity.
    await rec.tap(find.byIcon(Icons.check_rounded).first, after: 40);
    await rec.tap(find.text('Activity').first, after: 45);
    await rec.hold(20);
    // ignore: avoid_print
    print('FRAMES entry ${rec.frames}');
  }, skip: Platform.environment['RECORD'] != 'entry');

  double pr() => double.tryParse(Platform.environment['PR'] ?? '') ?? 3;

  testWidgets('accounts', (WidgetTester tester) async {
    final String dir = '$root/accounts';
    Directory(dir).createSync(recursive: true);
    final MoneyStore store = await _store();
    await _pump(tester, store, tab: 5);
    addTearDown(() => FiguresPrivacy.setForTest(false));
    final _Rec rec = _Rec(tester, dir, pixelRatio: pr());
    await rec.hold(55);
    await rec.scroll(const Offset(0, -170), steps: 24, settle: 20);
    await rec.hold(30);
    // ignore: avoid_print
    print('FRAMES accounts ${rec.frames}');
  }, skip: Platform.environment['RECORD'] != 'accounts');

  testWidgets('analysis', (WidgetTester tester) async {
    final String dir = '$root/analysis';
    Directory(dir).createSync(recursive: true);
    final MoneyStore store = await _store();
    await _pump(tester, store, tab: 2);
    addTearDown(() => FiguresPrivacy.setForTest(false));
    final _Rec rec = _Rec(tester, dir, pixelRatio: pr());
    await rec.hold(45);
    // One month back: the numbers change under the chart.
    await rec.tap(find.byIcon(Icons.chevron_left_rounded).first, after: 40);
    await rec.hold(15);
    await rec.tap(find.byIcon(Icons.chevron_right_rounded).first, after: 40);
    await rec.hold(10);
    // Expenses to Income.
    await rec.tap(find.text('Income').first, after: 45);
    await rec.hold(20);
    // ignore: avoid_print
    print('FRAMES analysis ${rec.frames}');
  }, skip: Platform.environment['RECORD'] != 'analysis');

  testWidgets('bills', (WidgetTester tester) async {
    final String dir = '$root/bills';
    Directory(dir).createSync(recursive: true);
    final MoneyStore store = await _store();
    await _pump(tester, store, tab: 3);
    addTearDown(() => FiguresPrivacy.setForTest(false));
    final _rec = _Rec(tester, dir, pixelRatio: pr());
    final MoneyStrings t = MoneyStrings(store.uiLang);
    await _rec.hold(45);
    // Pay: the sheet that records the transaction, then the row says paid.
    await _rec.tap(find.text(t.payLabel).first, after: 45);
    await _rec.tap(find.text(t.recordPayment).last, after: 50);
    await _rec.hold(18);
    // The transaction it recorded, at the top of Activity.
    await _rec.tap(find.byIcon(Icons.receipt_long_rounded).last, after: 45);
    // Long enough for the toast's own timer to expire inside the recording.
    await _rec.hold(120);
    // ignore: avoid_print
    print('FRAMES bills ${_rec.frames}');
  }, skip: Platform.environment['RECORD'] != 'bills');

  testWidgets('budgets', (WidgetTester tester) async {
    final String dir = '$root/budgets';
    Directory(dir).createSync(recursive: true);
    final MoneyStore store = await _store();
    await _pump(tester, store, tab: 4);
    addTearDown(() => FiguresPrivacy.setForTest(false));
    final _Rec rec = _Rec(tester, dir, pixelRatio: pr());
    final MoneyStrings t = MoneyStrings(store.uiLang);
    await rec.hold(40);
    await rec.tap(find.text(t.edit).first, after: 35);
    // A lower limit on the first row: the bar fills as the number is typed.
    // The first field on the page is the search box; the first row's limit is
    // the one after it.
    final Finder first = find.byType(TextField).at(1);
    await tester.enterText(first, '1');
    await rec.hold(8);
    await tester.enterText(first, '10');
    await rec.hold(8);
    await tester.enterText(first, '100');
    await rec.hold(8);
    await tester.enterText(first, '1000');
    await rec.hold(34);
    await rec.tap(find.text(t.saveBudgets).first, after: 45);
    await rec.hold(25);
    // ignore: avoid_print
    print('FRAMES budgets ${rec.frames}');
  }, skip: Platform.environment['RECORD'] != 'budgets');

  testWidgets('swipes', (WidgetTester tester) async {
    final String dir = '$root/swipes';
    Directory(dir).createSync(recursive: true);
    final MoneyStore store = await _store();
    await _pump(tester, store);
    addTearDown(() => FiguresPrivacy.setForTest(false));
    final _Rec rec = _Rec(tester, dir, pixelRatio: pr());
    await rec.hold(30);
    await rec.tap(find.byIcon(Icons.insights_rounded).last, after: 26);
    await rec.tap(find.byIcon(Icons.data_usage_rounded).last, after: 26);
    await rec.tap(find.byIcon(Icons.account_balance_wallet_rounded).last, after: 40);
    // ignore: avoid_print
    print('FRAMES swipes ${rec.frames}');
  }, skip: Platform.environment['RECORD'] != 'swipes');

  testWidgets('accent', (WidgetTester tester) async {
    final String dir = '$root/accent';
    Directory(dir).createSync(recursive: true);
    final MoneyStore store = await _store();
    await _pump(tester, store);
    addTearDown(() => FiguresPrivacy.setForTest(false));
    final _Rec rec = _Rec(tester, dir, pixelRatio: pr());
    final MoneyStrings t = MoneyStrings(store.uiLang);
    await rec.hold(24);
    await rec.tap(find.bySemanticsLabel(t.profileTitle).first, after: 40);
    await tester.dragUntilVisible(
      find.bySemanticsLabel('Teal'),
      find.byType(Scrollable).last,
      const Offset(0, -140),
    );
    await rec.hold(14);
    // Three accents, one after another: the whole app recolours each time.
    await rec.tap(find.bySemanticsLabel('Teal'), after: 34);
    await rec.tap(find.bySemanticsLabel('Rose'), after: 34);
    await rec.tap(find.bySemanticsLabel('Forest'), after: 30);
    // Back to Home so the recolour is seen on the screen he actually uses.
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await rec.hold(50);
    // ignore: avoid_print
    print('FRAMES accent ${rec.frames}');
  }, skip: !_want('accent'));

  testWidgets('theme', (WidgetTester tester) async {
    final String dir = '$root/theme';
    Directory(dir).createSync(recursive: true);
    final MoneyStore store = await _store();
    await _pump(tester, store);
    addTearDown(() => FiguresPrivacy.setForTest(false));
    final _Rec rec = _Rec(tester, dir, pixelRatio: pr());
    final MoneyStrings t = MoneyStrings(store.uiLang);
    await rec.hold(24);
    await rec.tap(find.bySemanticsLabel(t.profileTitle).first, after: 40);
    await tester.dragUntilVisible(
      find.text(t.lightLabel).first,
      find.byType(Scrollable).last,
      const Offset(0, -140),
    );
    await rec.hold(14);
    await rec.tap(find.text(t.lightLabel).first, after: 45);
    await rec.hold(10);
    await rec.tap(find.text(t.darkLabel).first, after: 45);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await rec.hold(40);
    // ignore: avoid_print
    print('FRAMES theme ${rec.frames}');
  }, skip: !_want('theme'));
}
