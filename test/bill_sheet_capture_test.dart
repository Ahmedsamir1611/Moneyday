/// The Add bill sheet, whole, at the width of his phone.
///
/// He reported the two buttons cut off at the bottom, the dates reading as text
/// boxes, and the category as a short flat list. This is the picture that says
/// whether those three are fixed - and it is regenerated on demand, because the
/// sheet carries today's month:
///   BILL_CAPTURE=1 flutter test test/bill_sheet_capture_test.dart --update-goldens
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

MoneyData _data(String lang) => MoneyData(
  settings: Settings(lang: lang, currency: 'EGP', monthStart: 1),
  month: '2026-12',
  accounts: <Account>[
    Account(id: 'cib', name: 'CIB', opening: 10000, currency: 'EGP'),
    Account(id: 'cash', name: 'Cash', opening: 250, currency: 'EGP'),
  ],
  categories: <Category>[
    Category(id: 'home', en: 'Home', ar: 'البيت'),
    Category(id: 'bills', en: 'Bills', ar: 'فواتير', group: 'home'),
    Category(id: 'net', en: 'Internet', ar: 'الإنترنت', group: 'bills'),
    Category(id: 'food', en: 'Food', ar: 'الأكل'),
    Category(id: 'groc', en: 'Groceries', ar: 'بقالة', group: 'food'),
  ],
  budgets: <String, double>{},
  goals: <Goal>[],
  bills: <Bill>[],
  entries: <Entry>[],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(_fonts);
  _payCapture();

  for (final String lang in <String>['en', 'ar']) {
    testWidgets(
      'the add-bill sheet, $lang',
      skip: Platform.environment['BILL_CAPTURE'] != '1',
      (WidgetTester tester) async {
        // His phone's width, and a tall enough window that the whole sheet is
        // in one picture. The 34 at the bottom is the gesture bar.
        tester.view.physicalSize = const Size(364, 1500);
        tester.view.devicePixelRatio = 1;
        tester.view.padding = const FakeViewPadding(bottom: 34);
        tester.view.viewPadding = const FakeViewPadding(bottom: 34);
        addTearDown(tester.view.reset);

        SharedPreferences.setMockInitialValues(<String, Object>{});
        final MoneyStore store = MoneyStore();
        await store.load();
        store.uiLang = lang;
        store.data = _data(lang);
        final MoneyStrings t = MoneyStrings(lang);

        await tester.pumpWidget(
          MaterialApp(
            home: MoneyScope(
              palette: Palette.dark,
              strings: t,
              rtl: t.ar,
              store: store,
              child: Scaffold(body: BillsScreen(store: store)),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));

        await tester.tap(find.text(t.addBill).first);
        await tester.pumpAndSettle();

        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/bill_sheet_$lang.png'),
        );

        // The account field, which used to be a row of name-only chips: it
        // opens the same sheet the entry page opens, with each account's bank
        // mark and its currency.
        await tester.tap(find.text('CIB').first);
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/bill_account_$lang.png'),
        );
        tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        await tester.pumpAndSettle();

        // And the category sheet it opens: the same tree the entry page opens.
        await tester.tap(find.text(t.chooseCategory).first);
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/bill_category_$lang.png'),
        );
      },
    );
  }
}

MoneyData _payData(String lang) => MoneyData(
  settings: Settings(lang: lang, currency: 'EGP', monthStart: 1),
  month: '2026-12',
  // No account at all: the bill is in pounds and nothing here can pay it,
  // which is the state the field and the picker have to say out loud instead
  // of opening empty.
  accounts: <Account>[],
  categories: <Category>[
    Category(id: 'home', en: 'Home', ar: 'البيت'),
    Category(id: 'bills', en: 'Bills', ar: 'فواتير', group: 'home'),
    Category(id: 'net', en: 'Internet', ar: 'الإنترنت', group: 'bills'),
  ],
  budgets: <String, double>{},
  goals: <Goal>[],
  bills: <Bill>[
    Bill(id: 'net', name: 'Netflix', amount: 12, day: 5, categoryId: 'net'),
  ],
  entries: <Entry>[],
);

/// The pay sheet, whose account field is the same field the bill sheet and the
/// entry page carry - and the picker it opens when the bill's currency has no
/// account behind it.
void _payCapture() {
  for (final String lang in <String>['en', 'ar']) {
    testWidgets(
      'the pay sheet, $lang',
      skip: Platform.environment['BILL_CAPTURE'] != '1',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(364, 1500);
        tester.view.devicePixelRatio = 1;
        tester.view.padding = const FakeViewPadding(bottom: 34);
        tester.view.viewPadding = const FakeViewPadding(bottom: 34);
        addTearDown(tester.view.reset);

        SharedPreferences.setMockInitialValues(<String, Object>{});
        final MoneyStore store = MoneyStore();
        await store.load();
        store.uiLang = lang;
        store.data = _payData(lang);
        final MoneyStrings t = MoneyStrings(lang);

        await tester.pumpWidget(
          MaterialApp(
            home: MoneyScope(
              palette: Palette.dark,
              strings: t,
              rtl: t.ar,
              store: store,
              child: Scaffold(body: BillsScreen(store: store)),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));

        await tester.tap(find.text(t.payLabel).first);
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/pay_sheet_$lang.png'),
        );

        // The bill is in a currency no account holds: the field says so, and
        // the picker it opens says what the rule is instead of opening blank.
        await tester.tap(find.text(t.pickAccount).first);
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/pay_account_$lang.png'),
        );
      },
    );
  }
}
