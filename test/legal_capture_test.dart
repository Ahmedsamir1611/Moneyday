/// The legal page as it actually draws, so the text can be read rather than
/// trusted: the lead-ins are set bold, the bullets keep their dot, and the
/// Arabic runs right to left with the same hierarchy.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/legal_text.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/legal_page.dart';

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
}) async {
  tester.view.physicalSize = const Size(1092, 2400);
  tester.view.devicePixelRatio = 3;
  tester.view.padding = const FakeViewPadding(top: 44, bottom: 34);
  tester.view.viewPadding = const FakeViewPadding(top: 44, bottom: 34);
  addTearDown(tester.view.reset);
  final MoneyStrings t = MoneyStrings(lang);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: LegalPage(
        title: t.ar ? 'سياسة الخصوصية' : 'Privacy Policy',
        blocks: t.ar ? kPrivacyAr : kPrivacyEn,
        palette: light ? Palette.light : Palette.dark,
        strings: t,
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_fonts);

  testWidgets('the privacy page, the lead-ins set bold, both languages', (
    WidgetTester tester,
  ) async {
    if (Platform.environment['LEGAL_CAPTURE'] != '1') return;
    for (final String lang in <String>['en', 'ar']) {
      await _pump(tester, lang);
      // Scroll to the section that carries the lead-ins, so the capture shows
      // the thing that was wrong: the markers are gone and the names are bold.
      await tester.scrollUntilVisible(
        find.text(lang == 'ar' ? 'التطبيق بيجمع إيه' : 'What the app collects'),
        320,
      );
      await tester.pump(const Duration(milliseconds: 200));
      await expectLater(
        find.byType(LegalPage),
        matchesGoldenFile('goldens/legal_privacy_$lang.png'),
      );
    }
  });

  testWidgets('the security section, both languages, light and dark', (
    WidgetTester tester,
  ) async {
    if (Platform.environment['LEGAL_CAPTURE'] != '1') return;
    for (final String lang in <String>['en', 'ar']) {
      for (final bool light in <bool>[false, true]) {
        await _pump(tester, lang, light: light);
        await tester.scrollUntilVisible(
          find.text(lang == 'ar' ? 'الأمان' : 'Security'),
          320,
        );
        await tester.pump(const Duration(milliseconds: 200));
        await expectLater(
          find.byType(LegalPage),
          matchesGoldenFile(
            'goldens/legal_security_${lang}_${light ? 'light' : 'dark'}.png',
          ),
        );
      }
    }
  });
}
