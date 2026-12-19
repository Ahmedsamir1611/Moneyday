/// A capture of the entry sheet's category picker with a group open, taken by
/// driving the screen: the sheet opens, the field is tapped, the group is
/// tapped, and the frame is written out.
import 'dart:io';

import 'package:flutter/material.dart';

import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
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
    'PlexArabic': <String>['assets/fonts/IBMPlexSansArabic-Bold.ttf'],
  };
  // The icon font lives in the Flutter SDK, not in the app's assets, and the
  // test renderer has none of its own: without it every icon is a box.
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
    categories: <Category>[
      Category(id: 'food', en: 'Food', ar: 'الأكل'),
      Category(id: 'groceries', en: 'Groceries', ar: 'بقالة', group: 'food'),
      Category(
        id: 'restaurants',
        en: 'Restaurants',
        ar: 'مطاعم',
        group: 'food',
      ),
      Category(id: 'home', en: 'Home', ar: 'البيت'),
      Category(id: 'rent', en: 'Rent', ar: 'إيجار', group: 'home'),
    ],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[],
    entries: <Entry>[],
  );
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadFonts);

  testWidgets(
    'the picker shows the group as a card with its children under it',
    (WidgetTester tester) async {
      final MoneyStore store = await _store();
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
                onPressed: () => showEntryPage(c, store: store),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      for (int i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      // The category field, then the group inside the picker.
      final Finder field = find.text('اختار تصنيف').first;
      expect(
        field,
        findsOneWidget,
        reason: 'the category field is on the sheet',
      );
      await tester.tap(field);
      for (int i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      final Finder group = find.text('البيت');
      expect(group, findsWidgets, reason: 'the group is a row in the picker');
      await tester.tap(group.last);
      for (int i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      // The capture is only comparable where the SDK's icon font was found: on
      // another machine the icons are boxes and the comparison would fail for a
      // reason that has nothing to do with the screen.
      if (!_iconsLoaded) return;
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/category_picker_ar.png'),
      );
    },
  );
}
