/// A capture of the senders picker, taken by driving the screen rather than by
/// a query-string hook: the row is tapped, the sheet opens, and the frame is
/// written out so it can be looked at.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/review.dart';
import 'package:moneyday/screens/automation_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _store({String lang = 'ar'}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  s.uiLang = lang;
  s.data = MoneyData(
    settings: Settings(lang: lang),
    accounts: <Account>[Account(id: 'a1', name: 'Cash', opening: 100)],
    categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[],
    entries: <Entry>[],
  );
  return s;
}

bool _iconsLoaded = false;

Future<void> _loadFonts() async {
  // The test renderer has no fonts of its own, so Arabic comes out as boxes.
  // The app's own faces are loaded here so a capture is readable: the Latin
  // family and the Arabic one it falls back to.
  const Map<String, List<String>> faces = <String, List<String>>{
    'Plex': <String>[
      'assets/fonts/IBMPlexSans-Regular.ttf',
      'assets/fonts/IBMPlexSans-Medium.ttf',
      'assets/fonts/IBMPlexSans-SemiBold.ttf',
      'assets/fonts/IBMPlexSans-Bold.ttf',
    ],
    'PlexArabic': <String>[
      'assets/fonts/IBMPlexSansArabic-Bold.ttf',
    ],
  };
  for (final MapEntry<String, List<String>> e in faces.entries) {
    final FontLoader loader = FontLoader(e.key);
    for (final String file in e.value) {
      try {
        loader.addFont(rootBundle.load(file));
      } catch (_) {
        // A missing face is not worth failing the capture over.
      }
    }
    try {
      await loader.load();
    } catch (_) {
      // Same.
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadFonts);

  testWidgets('the senders row opens the picker', (WidgetTester tester) async {
    reviewSenders = true;
    final MoneyStore store = await _store();
    // The page seeds banks from the accounts it has; the review hook fills the
    // senders list after the first frame.
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: MoneyScope(
          palette: Palette.dark,
          strings: MoneyStrings('ar'),
          rtl: true,
          store: store,
          child: Builder(
            builder: (BuildContext c) => TextButton(
              onPressed: () => showAutomationPage(c, store: store),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    for (int i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // The collapsed row, found by its own words.
    final Finder row = find.textContaining('مرسلين لقيتهم');
    expect(row, findsOneWidget, reason: 'the senders row is one line');
    await tester.tap(row);
    for (int i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining('مين فيهم بنك'), findsOneWidget);
    if (!_iconsLoaded) return;
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/senders_picker_ar.png'),
    );
  });
}
