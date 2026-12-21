/// The way in, on a window: a card in the middle of the page at every width
/// and in both languages.
///
///   SIGNIN_CAPTURE=1 flutter test test/web_signin_capture_test.dart --update-goldens
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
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
  String lang,
  bool light,
  Size size,
) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding();
  tester.view.viewPadding = const FakeViewPadding();
  addTearDown(tester.view.reset);

  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore store = MoneyStore();
  await store.load();
  store.uiLang = lang;
  store.lightTheme = light;
  final MoneyStrings t = MoneyStrings(lang);
  final Palette p = light ? Palette.light : Palette.dark;

  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: kFont,
        scaffoldBackgroundColor: Colors.transparent,
        colorScheme: ColorScheme.fromSeed(
          seedColor: kAccent,
          brightness: light ? Brightness.light : Brightness.dark,
        ),
      ),
      home: MoneyScope(
        palette: p,
        strings: t,
        rtl: t.ar,
        store: store,
        child: MediaQuery(
          data: MediaQueryData(size: size),
          child: SignInPage(store: store, gate: true),
        ),
      ),
    ),
  );
  // The logo is an image: a capture that does not wait for the decode draws
  // an empty tile and reads as a missing asset.
  await tester.runAsync(() async {
    await precacheImage(
      const AssetImage('assets/brand/app_icon.png'),
      tester.element(find.byType(SignInPage)),
    );
  });
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_fonts);

  for (final (double w, double h, String tag) in <(double, double, String)>[
    (1440, 1000, '1440'),
    (1280, 900, '1280'),
    (900, 900, '900'),
    (364, 900, '364'),
  ]) {
    for (final String lang in <String>['en', 'ar']) {
      for (final bool light in <bool>[false, true]) {
        testWidgets('sign in at $tag $lang ${light ? 'light' : 'dark'}', (
          WidgetTester tester,
        ) async {
          await _pump(tester, lang, light, Size(w, h));
          expect(tester.takeException(), isNull);
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile(
              'goldens/signin_${tag}_${lang}_${light ? 'light' : 'dark'}.png',
            ),
          );
        }, skip: Platform.environment['SIGNIN_CAPTURE'] != '1');
      }
    }
  }
}
