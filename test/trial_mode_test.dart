/// The trial: what it says, and what it is allowed to write.
///
///   TRIAL_CAPTURE=1 flutter test test/trial_mode_test.dart --update-goldens
///
/// The first test is the safety one and runs always: a trial writes only under
/// its own prefix, and a signed-in launch reads nothing from it.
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
import 'package:moneyday/design/trial_bar.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/signin_page.dart';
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

/// A month that looks like somebody's, so the strip is seen over real rows
/// rather than over an empty page.
MoneyData _data() => MoneyData(
  settings: Settings(monthStart: 1),
  month: '2026-12',
  accounts: <Account>[
    Account(
      id: 'cash',
      name: 'Cash',
      currency: 'EGP',
      kind: 'cash',
      opening: 4000,
    ),
    Account(
      id: 'hsbc',
      name: 'HSBC',
      currency: 'EGP',
      kind: 'bank',
      opening: 8450,
    ),
  ],
  categories: <Category>[
    Category(id: 'food', en: 'Food', ar: 'أكل'),
    Category(id: 'transport', en: 'Transport', ar: 'مواصلات'),
    Category(id: 'home', en: 'Home', ar: 'البيت'),
  ],
  budgets: <String, double>{'food': 2000},
  goals: <Goal>[],
  bills: <Bill>[],
  entries: <Entry>[
    Entry(
      id: 'e1',
      date: '20261203',
      amount: 3440,
      type: 'out',
      categoryId: 'food',
      accountId: 'hsbc',
      merchant: 'Talabat',
      description: '',
      month: '2026-12',
      time: '13:10',
    ),
    Entry(
      id: 'e2',
      date: '20261208',
      amount: 1330,
      type: 'out',
      categoryId: 'transport',
      accountId: 'cash',
      merchant: 'Uber',
      description: '',
      month: '2026-12',
      time: '09:20',
    ),
    Entry(
      id: 'e3',
      date: '20261210',
      amount: 780,
      type: 'out',
      categoryId: 'home',
      accountId: 'cash',
      merchant: 'Hardware',
      description: '',
      month: '2026-12',
      time: '18:02',
    ),
  ],
);

Future<MoneyStore> _trialStore(String lang) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore store = MoneyStore();
  await store.load();
  store.uiLang = lang;
  store.data = _data();
  store.session = 'guest';
  store.loaded = true;
  return store;
}

Widget _app(MoneyStore store, String lang, Widget child) {
  final MoneyStrings t = MoneyStrings(lang);
  return MaterialApp(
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
      child: child,
    ),
  );
}

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(364, 800);
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(top: 26, bottom: 34);
  tester.view.viewPadding = const FakeViewPadding(top: 26, bottom: 34);
  addTearDown(tester.view.reset);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(_fonts);

  // ---------------------------------------------------------------------
  // The safety test. It does not look at pixels: it watches the phone's own
  // storage while a trial is used, and it fails if a single key outside the
  // trial's namespace is written.
  // ---------------------------------------------------------------------
  test('a trial writes only inside its own namespace', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    await store.load();
    await store.startTrial();
    expect(store.trial, isTrue);

    // Use it the way a person would: an account, an entry, a setting.
    store.data.accounts.add(
      Account(id: 'a1', name: 'Cash', currency: 'EGP', kind: 'cash', opening: 500),
    );
    store.data.entries.add(
      Entry(
        id: 'x1',
        date: '20261226',
        amount: 120,
        type: 'out',
        categoryId: 'food',
        accountId: 'a1',
        merchant: 'Koshary',
        description: '',
        month: '2026-12',
        time: '20:00',
      ),
    );
    await store.persist(wait: true);

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<String> keys = prefs.getKeys().toList();
    final List<String> outside = keys
        .where((String k) => !k.startsWith(MoneyStore.kTrialPrefix))
        // Two keys are not ledger data and are deliberately shared: the
        // session marker, and the interface settings (language, theme, accent),
        // which are the device's preferences and are read before the store
        // opens. Everything else a trial writes must be inside its namespace.
        .where(
          (String k) => k != MoneyStore.kSession && k != MoneyStore.kSettings,
        )
        .toList();
    expect(
      outside,
      isEmpty,
      reason: 'a trial wrote outside its namespace: $outside',
    );
    expect(
      keys.any((String k) => k.startsWith('${MoneyStore.kTrialPrefix}'
          '${MoneyStore.kEntries}')),
      isTrue,
      reason: 'the trial did not write its own entries',
    );

    // A signed-in launch reads the account keys, and the trial wrote none of
    // them: this is the assertion that matters, and it is checked on the keys
    // themselves rather than through a load, so it cannot pass by accident.
    expect(prefs.getString(MoneyStore.kEntries), isNull);
    expect(prefs.getString(MoneyStore.kAccounts), isNull);
    expect(prefs.getString(MoneyStore.kCategories), isNull);
    expect(prefs.getString(MoneyStore.kBills), isNull);
  });

  test('a trial opens empty even on a phone that held an account', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      MoneyStore.kEntries:
          '[{"id":"old","date":"20261201","amount":999,"type":0,"categoryId":"food","accountId":"a","merchant":"Old","description":"","month":"2026-12","time":"10:00"}]',
      MoneyStore.kAccounts:
          '[{"id":"a","name":"HSBC","currency":"EGP","kind":"bank","opening":1000}]',
    });
    final MoneyStore store = MoneyStore();
    await store.load();
    await store.startTrial();
    expect(store.data.entries, isEmpty);
    expect(store.data.accounts, isEmpty);
  });

  test('keeping a trial never overwrites an account that has rows', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    await store.load();
    await store.startTrial();
    store.data.accounts.add(
      Account(id: 'a1', name: 'Cash', currency: 'EGP', kind: 'cash', opening: 500),
    );
    store.data.entries.add(
      Entry(
        id: 'x1',
        date: '20261226',
        amount: 120,
        type: 'out',
        categoryId: 'food',
        accountId: 'a1',
        merchant: 'Koshary',
        description: '',
        month: '2026-12',
        time: '20:00',
      ),
    );
    await store.persist(wait: true);

    // The account side, with a ledger of its own already in it.
    store.session = 'account';
    store.data = _data();
    final int entries = store.data.entries.length;
    final int accounts = store.data.accounts.length;
    final bool kept = await store.keepTrialInAccount();
    expect(kept, isFalse, reason: 'a trial was allowed over a real ledger');
    expect(store.data.entries.length, entries);
    expect(store.data.accounts.length, accounts);
  });

  test('keep: a fresh account takes the trial, and the trial keys go', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    await store.load();
    await store.startTrial();

    // What a person makes in a trial: an account, and an entry against it.
    store.data.accounts.add(
      Account(id: 'a1', name: 'Cash', currency: 'EGP', kind: 'cash', opening: 900),
    );
    store.data.entries.add(
      Entry(
        id: 'x1',
        date: '20261226',
        amount: 120,
        type: 'out',
        categoryId: 'food',
        accountId: 'a1',
        merchant: 'Koshary',
        description: '',
        month: '2026-12',
        time: '20:00',
      ),
    );
    await store.persist(wait: true);
    final ({int entries, int accounts, int bills}) made =
        await store.trialSummary();
    expect(made.entries, 1);
    expect(made.accounts, 1);

    // The account side: a brand-new account, which holds nothing.
    store.session = 'account';
    store.data = emptyData();
    final bool kept = await store.keepTrialInAccount();
    expect(kept, isTrue);
    expect(store.data.entries.length, 1);
    expect(store.data.accounts.length, 1);
    expect(store.data.entries.first.merchant, 'Koshary');

    // And the trial's own keys are gone, so the question cannot come back.
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getKeys().where((String k) => k.startsWith(MoneyStore.kTrialPrefix)),
      isEmpty,
    );
    final ({int entries, int accounts, int bills}) after =
        await store.trialSummary();
    expect(after.entries, 0);
    expect(after.accounts, 0);
  });

  test('start clean: the trial goes and the account stays empty', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    await store.load();
    await store.startTrial();
    store.data.accounts.add(
      Account(id: 'a1', name: 'Cash', currency: 'EGP', kind: 'cash', opening: 900),
    );
    await store.persist(wait: true);

    store.session = 'account';
    store.data = emptyData();
    await store.discardTrialData();
    expect(store.data.accounts, isEmpty);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getKeys().where((String k) => k.startsWith(MoneyStore.kTrialPrefix)),
      isEmpty,
    );
    // The session is untouched: starting clean is not signing out.
    expect(store.session, 'account');
  });

  // ---------------------------------------------------------------------
  // Captures: real widgets, real fonts, phone width.
  // ---------------------------------------------------------------------
  for (final String lang in <String>['en', 'ar']) {
    testWidgets('the trial entry on the gate, $lang', (
      WidgetTester tester,
    ) async {
      _phone(tester);
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final MoneyStore store = MoneyStore();
      await store.load();
      store.uiLang = lang;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(store, lang, SignInPage(store: store, gate: true)),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/trial_1_gate_$lang.png'),
      );
    }, skip: Platform.environment['TRIAL_CAPTURE'] != '1');

    testWidgets('a trial on its first run: empty, $lang', (
      WidgetTester tester,
    ) async {
      _phone(tester);
      // The real way in, with nothing seeded: what a person sees the moment
      // they tap "Try without an account".
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final MoneyStore store = MoneyStore();
      await store.load();
      store.uiLang = lang;
      await store.startTrial();
      final MoneyStrings t = MoneyStrings(lang);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(store, lang, Shell(store: store, palette: Palette.dark, strings: t)),
      );
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/trial_0_first_run_$lang.png'),
      );
    }, skip: Platform.environment['TRIAL_CAPTURE'] != '1');

    testWidgets('the trial strip over the app, $lang', (
      WidgetTester tester,
    ) async {
      _phone(tester);
      final MoneyStore store = await _trialStore(lang);
      final MoneyStrings t = MoneyStrings(lang);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(
          store,
          lang,
          Shell(
            store: store,
            palette: Palette.dark,
            strings: t,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/trial_2_home_seeded_$lang.png'),
      );
    }, skip: Platform.environment['TRIAL_CAPTURE'] != '1');

    testWidgets('the trial notice, opened from the strip, $lang', (
      WidgetTester tester,
    ) async {
      _phone(tester);
      final MoneyStore store = await _trialStore(lang);
      final MoneyStrings t = MoneyStrings(lang);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(
          store,
          lang,
          Shell(store: store, palette: Palette.dark, strings: t),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byType(TrialBar));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/trial_3_notice_$lang.png'),
      );
    }, skip: Platform.environment['TRIAL_CAPTURE'] != '1');

    testWidgets('the keep question, $lang', (WidgetTester tester) async {
      _phone(tester);
      final MoneyStore store = await _trialStore(lang);
      final MoneyStrings t = MoneyStrings(lang);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(
          store,
          lang,
          Builder(
            builder: (BuildContext c) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                showTrialKeepDialog(
                  c,
                  p: Palette.dark,
                  t: t,
                  entries: 14,
                  accounts: 3,
                  bills: 2,
                );
              });
              return Scaffold(
                backgroundColor: Palette.dark.canvas,
                body: SizedBox.expand(),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/trial_4_keep_$lang.png'),
      );
    }, skip: Platform.environment['TRIAL_CAPTURE'] != '1');
  }
}
