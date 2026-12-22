/// The tour he sees on a fresh install, with the automation slide gone.
///
/// It used to have four pages: the last of the automation ones was headed "Your
/// bank messages write themselves in" and drew a CIB message becoming a
/// Carrefour entry. Nothing reads messages any more, so the page is gone - and
/// the dots have to follow it, or the tour says four pages and shows three.
///   ONBOARDING_CAPTURE=1 flutter test test/onboarding_capture_test.dart --update-goldens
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
import 'package:moneyday/screens/onboarding_page.dart';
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

Future<MoneyStore> _store(String lang) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  s.uiLang = lang;
  return s;
}

Future<void> _pump(WidgetTester tester, String lang) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final MoneyStore store = await _store(lang);
  final MoneyStrings t = MoneyStrings(lang);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: MoneyScope(
        palette: Palette.dark,
        strings: t,
        rtl: t.ar,
        store: store,
        child: OnboardingPage(store: store, onDone: (bool _) {}),
      ),
    ),
  );
  // The brand mark is an image, and a golden taken before it decodes shows an
  // empty tile: the header looked like a missing asset on a screen that has
  // one. Decoded here, the way the app has it by the first frame.
  await tester.runAsync(() async {
    await precacheImage(
      const AssetImage('assets/brand/app_icon.png'),
      tester.element(find.byType(OnboardingPage)),
    );
  });
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_fonts);

  testWidgets('the tour has three pages and no bank-message slide', (
    WidgetTester tester,
  ) async {
    await _pump(tester, 'en');
    final MoneyStrings t = MoneyStrings('en');

    // Page one is the hero, and the tour opens on it.
    expect(find.text(t.onbTitle1), findsOneWidget);

    // Walk to the end: the automation page must never appear, and the last
    // page must be the card one, which is what came after it.
    for (int i = 0; i < 2; i++) {
      await tester.fling(find.byType(PageView), const Offset(-500, 0), 1200);
      await tester.pumpAndSettle();
    }
    expect(
      find.textContaining('bank messages'),
      findsNothing,
      reason: 'nothing in the tour talks about reading messages',
    );
    expect(
      find.textContaining('teach'),
      findsNothing,
      reason: 'and nothing offers to be taught a rule',
    );
    expect(find.text(t.onbTitle4), findsOneWidget, reason: 'the card page is last');
  });

  testWidgets(
    'the tour, as it is drawn',
    skip: Platform.environment['ONBOARDING_CAPTURE'] != '1',
    (WidgetTester tester) async {
      await _pump(tester, 'en');
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/onboarding_1_en.png'),
      );
      final MoneyStrings t = MoneyStrings('en');
      for (int i = 0; i < 2; i++) {
        await tester.fling(find.byType(PageView), const Offset(-500, 0), 1200);
        await tester.pumpAndSettle();
      }
      expect(find.text(t.onbTitle4), findsOneWidget);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/onboarding_last_en.png'),
      );
    },
  );
}
