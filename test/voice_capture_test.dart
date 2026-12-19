import 'dart:async';

/// A capture of the entry sheet's keypad in Arabic, taken by driving the
/// screen: the sheet opens, the amount field is tapped, a few keys are pressed,
/// and the frame is written out.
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
import 'package:moneyday/data/voice.dart';
import 'package:moneyday/screens/entry_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

bool _iconsLoaded = false;

Future<void> _loadFonts() async {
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
    _iconsLoaded = true;
    final FontLoader loader = FontLoader('MaterialIcons')
      ..addFont(
        File(icons)
            .readAsBytes()
            .then((List<int> b) => ByteData.view(Uint8List.fromList(b).buffer)),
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

Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  s.uiLang = 'ar';
  s.data = MoneyData(
    settings: Settings(lang: 'ar'),
    accounts: <Account>[Account(id: 'a1', name: 'Cash', opening: 100)],
    categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[],
    entries: <Entry>[],
  );
  return s;
}

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadFonts);
  tearDown(() => VoiceInput.testListener = null);

  testWidgets('the sheet shows it is listening, then what it heard', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store();
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final Completer<VoiceResult> done = Completer<VoiceResult>();
    VoiceInput.testListener = (String locale, void Function(String) onPartial) {
      onPartial('صرفت 75 جنيه');
      return done.future;
    };
    await tester.pumpWidget(
      MaterialApp(
        home: MoneyScope(
          palette: Palette.dark,
          strings: MoneyStrings('ar'),
          rtl: true,
          store: store,
          child: Builder(
            builder: (BuildContext c) => TextButton(
              onPressed: () => showEntryPage(
                c,
                store: store,
                now: DateTime(2026, 12, 19, 14, 20),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await _settle(tester);
    final Finder mic = find.byIcon(Icons.mic_rounded);
    expect(mic, findsOneWidget, reason: 'the mic button is on the sheet');
    await tester.tap(mic);
    await _settle(tester);
    // While the phone is still listening: the equaliser icon and the sentence
    // arriving as it is recognised.
    expect(find.byIcon(Icons.graphic_eq_rounded), findsOneWidget);
    expect(find.text('صرفت ٧٥ جنيه'), findsOneWidget);
    if (_iconsLoaded) {
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/voice_listening_ar.png'),
      );
    }
    done.complete(const VoiceResult(text: 'صرفت 75 جنيه من بقالة'));
    await _settle(tester);
    // The toast it shows after a sentence schedules its own timer; let it run
    // out so the test does not end with one pending.
    await tester.pump(const Duration(seconds: 5));
    expect(find.byIcon(Icons.mic_rounded), findsOneWidget);
    if (_iconsLoaded) {
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/voice_filled_ar.png'),
      );
    }
  });
}
