/// When the phone has no Arabic recogniser, the sheet says where to fix it and
/// offers the way there.
///
/// His report: English works, Arabic does not, and the app says there is no
/// Arabic on the device. That is the truth about his phone, not a bug - but
/// leaving him to work out where to install it is the same problem in a nicer
/// font. The sheet now names the place and gives him a button that opens it.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/voice.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/entry_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

bool _fonts = false;

Future<void> _loadFonts() async {
  const Map<String, List<String>> faces = <String, List<String>>{
    'Plex': <String>[
      'assets/fonts/IBMPlexSans-Regular.ttf',
      'assets/fonts/IBMPlexSans-SemiBold.ttf',
      'assets/fonts/IBMPlexSans-Bold.ttf',
    ],
    'PlexArabic': <String>[
      'assets/fonts/IBMPlexSansArabic-Regular.ttf',
      'assets/fonts/IBMPlexSansArabic-SemiBold.ttf',
      'assets/fonts/IBMPlexSansArabic-Bold.ttf',
    ],
  };
  const String icons =
      '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  if (File(icons).existsSync()) {
    _fonts = true;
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

  testWidgets('a phone with no Arabic recogniser is told where to fix it', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store();
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final List<String> asked = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('moneyday/notify'), (
          MethodCall call,
        ) async {
          asked.add(call.method);
          return true;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('moneyday/notify'),
            null,
          ),
    );

    VoiceInput.testListener = (String locale, void Function(String) onPartial) {
      return Future<VoiceResult>.value(
        const VoiceResult(error: 'no-language'),
      );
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
    await tester.tap(find.byIcon(Icons.mic_rounded));
    await _settle(tester);

    const MoneyStrings t = MoneyStrings('ar');
    expect(
      find.text(t.voiceWhereToFix),
      findsOneWidget,
      reason: 'the sheet says what is missing and where it goes',
    );
    final Finder open = find.text(t.voiceOpenSettings);
    expect(open, findsOneWidget, reason: 'and offers the way there');

    await tester.tap(open);
    await _settle(tester);
    expect(
      asked,
      contains('openVoiceSettings'),
      reason: 'the button asks the phone for its speech settings page',
    );

    // The screen itself, so the line and the button are seen and not assumed.
    if (_fonts) {
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/voice_no_language_ar.png'),
      );
    }
  });
}
