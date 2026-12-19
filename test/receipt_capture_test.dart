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
import 'package:moneyday/data/attachments.dart';
import 'package:moneyday/data/format.dart';
import 'package:moneyday/data/receipt.dart';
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
  tearDown(() {
    pickPictureForTests = null;
    readPictureForTests = null;
    receiptReaderForTests = null;
  });

  testWidgets('a receipt is read, shown, and only then used', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store();
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    pickPictureForTests = () async => const PickedPicture(
      key: 'receipt-1.jpg',
      width: 900,
      height: 1200,
      bytes: 82000,
    );
    readPictureForTests = (String key) async =>
        Uint8List.fromList(<int>[1, 2, 3]);
    receiptReaderForTests = (Uint8List jpeg) async => const ReceiptRead(
      ok: true,
      total: 245.5,
      date: '2026-12-18',
      merchant: 'سوبر ماركت',
      confidence: 'high',
      left: 37,
    );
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
    final Finder read = find.text('اقرا إيصال');
    expect(read, findsOneWidget, reason: 'the read button is on the sheet');
    await tester.tap(read);
    await _settle(tester);
    // What the read found, before anything is written into the entry.
    expect(find.text(formatMoney(245.5)), findsWidgets);
    expect(find.text('سوبر ماركت'), findsWidgets);
    expect(find.text(MoneyStrings('ar').receiptLeft(37)), findsOneWidget);
    expect(find.text('استخدم الأرقام'), findsOneWidget);
    if (_iconsLoaded) {
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/receipt_read_ar.png'),
      );
    }
    await tester.tap(find.text('استخدم الأرقام'));
    await _settle(tester);
    expect(find.text('استخدم الأرقام'), findsNothing);
    // The numbers it read are in the entry: total, shop and the receipt's date.
    expect(find.text('سوبر ماركت'), findsWidgets);
    expect(find.text('١٨ ديسمبر ٢٠٢٦'), findsOneWidget);
    if (_iconsLoaded) {
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/receipt_used_ar.png'),
      );
    }
  });

  testWidgets('a refusal is said in its own sentence', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store();
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    pickPictureForTests = () async =>
        const PickedPicture(key: 'receipt-2.jpg', width: 900, height: 1200);
    readPictureForTests = (String key) async =>
        Uint8List.fromList(<int>[1, 2, 3]);
    receiptReaderForTests = (Uint8List jpeg) async => ReceiptRead.capped;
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
    await tester.tap(find.text('اقرا إيصال'));
    await _settle(tester);
    expect(find.textContaining('خلصت قراءات النهارده'), findsOneWidget);
    expect(find.text('استخدم الأرقام'), findsNothing);
    if (_iconsLoaded) {
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/receipt_capped_ar.png'),
      );
    }
  });
}
