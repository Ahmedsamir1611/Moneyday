/// Renders of the new sign-in landing, so the structure can be looked at before
/// anything is built on top of it. The artwork is the placeholder: it is here to
/// prove the layout holds, not to be judged as the design.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/login_artwork.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/legal_page.dart';
import 'package:moneyday/screens/signin_page.dart';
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

Future<void> _pump(
  WidgetTester tester,
  String lang, {
  bool light = false,
  String last = 'email',
}) async {
  final Palette p = light ? Palette.light : Palette.dark;
  // Rendered at the phone's own density, not at 1x: the artwork is a 2x/3x
  // asset, and a 2x bitmap squeezed to 1x is how a four-point star reads as a
  // plus sign in a capture that a real phone would never show.
  tester.view.physicalSize = const Size(1092, 2400);
  tester.view.devicePixelRatio = 3;
  tester.view.padding = const FakeViewPadding(top: 44, bottom: 34);
  tester.view.viewPadding = const FakeViewPadding(top: 44, bottom: 34);
  addTearDown(tester.view.reset);

  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore store = MoneyStore();
  await store.load();
  store.uiLang = lang;
  store.data = MoneyData(
    settings: Settings(monthStart: 25),
    accounts: <Account>[Account(id: 'a1', name: 'CIB', currency: 'EGP')],
    categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[],
    entries: <Entry>[],
  );
  await (await SharedPreferences.getInstance())
      .setString(SignInPage.lastMethodKey, last);
  final MoneyStrings t = MoneyStrings(lang);

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: MoneyScope(
        palette: p,
        strings: t,
        rtl: t.ar,
        store: store,
        // Keyed by what this render is, so a second render in one test starts
        // from the landing instead of inheriting the first one's state.
        child: SignInPage(
          key: ValueKey<String>('$lang-${light ? 'light' : 'dark'}-$last'),
          store: store,
          gate: true,
        ),
      ),
    ),
  );
  await tester.runAsync(() async {
    final Element at = tester.element(find.byType(SignInPage));
    await precacheImage(const AssetImage('assets/brand/app_icon.png'), at);
    await precacheImage(
      AssetImage(light ? LoginArtwork.lightAsset : LoginArtwork.darkAsset),
      at,
    );
    await precacheImage(const AssetImage('assets/brand/g-logo.png'), at);
  });
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_fonts);

  testWidgets('the landing, both themes, both languages', (
    WidgetTester tester,
  ) async {
    if (Platform.environment['SIGNIN_CAPTURE'] != '1') return;
    for (final String lang in <String>['en', 'ar']) {
      for (final bool light in <bool>[false, true]) {
        await _pump(tester, lang, light: light);
        await expectLater(
          find.byType(SignInPage),
          matchesGoldenFile(
            'goldens/signin_${lang}_${light ? 'light' : 'dark'}.png',
          ),
        );
      }
    }
  });

  testWidgets('the terms page', (WidgetTester tester) async {
    if (Platform.environment['SIGNIN_CAPTURE'] != '1') return;
    await _pump(tester, 'en');
    await tester.tapOnText(find.textRange.ofSubstring('Terms'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(LegalPage),
      matchesGoldenFile('goldens/signin_terms_en.png'),
    );
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
    await tester.tapOnText(find.textRange.ofSubstring('Privacy Policy'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(LegalPage),
      matchesGoldenFile('goldens/signin_privacy_en.png'),
    );
  });

  testWidgets('the email form behind it, both themes', (
    WidgetTester tester,
  ) async {
    if (Platform.environment['SIGNIN_CAPTURE'] != '1') return;
    for (final bool light in <bool>[false, true]) {
      await _pump(tester, 'en', light: light);
      await tester.tap(find.text('Continue with email'));
      await tester.pump(const Duration(milliseconds: 400));
      await expectLater(
        find.byType(SignInPage),
        matchesGoldenFile(
          'goldens/signin_form_en_${light ? 'light' : 'dark'}.png',
        ),
      );
    }
  });
}
