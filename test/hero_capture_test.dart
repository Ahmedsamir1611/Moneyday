/// A capture of the Home hero with his own numbers, so the line under the
/// balance can be looked at instead of described.
///
/// Period 25 Nov - 24 Dec, today the 20th (day 26 of 30), 113.37 in the
/// account, 70 income and 100.50 spent in the period. The line must read
/// "≈ 28.34 EGP a day".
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
import 'package:moneyday/screens/home_screen_b.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _fonts() async {
  Future<void> load(String family, List<String> files) async {
    final FontLoader loader = FontLoader(family);
    for (final String f in files) {
      loader.addFont(rootBundle.load(f));
    }
    await loader.load();
  }

  const String icons =
      '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  if (File(icons).existsSync()) {
    final FontLoader iconLoader = FontLoader('MaterialIcons')
      ..addFont(
        File(icons).readAsBytes().then(
          (List<int> b) => ByteData.view(Uint8List.fromList(b).buffer),
        ),
      );
    await iconLoader.load();
  }
  await load('Plex', <String>[
    'assets/fonts/IBMPlexSans-Regular.ttf',
    'assets/fonts/IBMPlexSans-Medium.ttf',
    'assets/fonts/IBMPlexSans-SemiBold.ttf',
    'assets/fonts/IBMPlexSans-Bold.ttf',
  ]);
  await load('PlexArabic', <String>[
    'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    'assets/fonts/IBMPlexSansArabic-Medium.ttf',
    'assets/fonts/IBMPlexSansArabic-SemiBold.ttf',
    'assets/fonts/IBMPlexSansArabic-Bold.ttf',
  ]);
}

Future<MoneyStore> _store({required bool ar, required double balance}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kSession: 'account',
    MoneyStore.kToken: 'token',
    MoneyStore.kEmail: 'ahmed@example.com',
  });
  final MoneyStore s = MoneyStore();
  await s.load();
  MoneyStore.pushOverride = () async => null;
  MoneyStore.refreshOverride = () async => null;
  MoneyStore.readProfileOverride = () async => <String, dynamic>{
    'id': 'u1',
    'display_name': ar ? 'أحمد' : 'Ahmed',
  };
  s.data = MoneyData(
    settings: Settings(lang: ar ? 'ar' : 'en', currency: 'EGP', monthStart: 25),
    accounts: <Account>[
      Account(
        id: 'cib',
        name: 'CIB',
        kind: 'bank',
        currency: 'EGP',
        opening: balance - 70 + 100.50,
      ),
    ],
    categories: <Category>[
      Category(id: 'food', en: 'Food', ar: 'الأكل'),
      Category(id: 'groceries', en: 'Groceries', ar: 'بقالة', group: 'food'),
      Category(id: 'income', en: 'Income', ar: 'الدخل'),
      Category(id: 'salary', en: 'Salary', ar: 'المرتب', group: 'income'),
    ],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[],
    entries: <Entry>[
      Entry(
        id: 'e1',
        date: '2026-11-26',
        amount: 70,
        type: 'in',
        accountId: 'cib',
        categoryId: 'salary',
        merchant: 'Salary',
        month: '2026-11',
      ),
      Entry(
        id: 'e2',
        date: '2026-12-10',
        amount: 100.50,
        type: 'out',
        accountId: 'cib',
        categoryId: 'groceries',
        merchant: 'Carrefour',
        month: '2026-11',
      ),
    ],
    month: '2026-11',
  );
  return s;
}

Widget _host(MoneyStore store, {required bool ar}) {
  final MoneyStrings t = MoneyStrings(ar ? 'ar' : 'en');
  return MaterialApp(
    home: MoneyScope(
      palette: Palette.dark,
      strings: t,
      rtl: ar,
      store: store,
      child: HomeScreenB(
        store: store,
        onOpenActivity: () {},
        onSelectTab: (int i) {},
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(_fonts);
  tearDown(() {
    MoneyStore.pushOverride = null;
    MoneyStore.refreshOverride = null;
    MoneyStore.readProfileOverride = null;
  });

  for (final bool ar in <bool>[false, true]) {
    for (final double balance in <double>[113.37, -30.50]) {
      testWidgets(
        'hero ${ar ? 'ar' : 'en'} $balance',
        // Regenerate with: HERO_CAPTURE=1 flutter test test/hero_capture_test.dart --update-goldens
        skip: Platform.environment['HERO_CAPTURE'] != '1',
        (WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 420);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        setNumeralsForLanguage(ar ? 'ar' : 'en');
        addTearDown(() => setNumeralsForLanguage('en'));
        final MoneyStore s = await _store(ar: ar, balance: balance);
        await tester.pumpWidget(_host(s, ar: ar));
        await tester.pumpAndSettle();
        final String name =
            'hero_${ar ? 'ar' : 'en'}_${balance < 0 ? 'over' : 'ok'}.png';
        // A picture for a person to look at, not a golden: the card carries
        // today's date ("Day 26 of 30"), so a stored image would be wrong by
        // tomorrow morning and the suite would go red for the calendar rather
        // than for the app. The numbers are guarded by hero_spend_line_test.
        await expectLater(
          find.byKey(const Key('home-hero')),
          matchesGoldenFile('goldens/$name'),
        );
        },
      );
    }
  }
}
