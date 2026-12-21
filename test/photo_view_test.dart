/// A picture opens over the page, the size of the screen, with Save and Cancel.
///
/// The tile on the entry page is 56px: enough to know a picture is attached,
/// not enough to read a receipt. This proves the tap opens the whole picture
/// and that both buttons do what they say, in both languages and both themes.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/attachments.dart';
import 'package:moneyday/design/picture_view.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';

/// A 1x1 PNG, so the image really decodes.
final Uint8List _png = Uint8List.fromList(<int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, //
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
  0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
]);

Widget _host(String lang, bool light) {
  final MoneyStrings t = MoneyStrings(lang);
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Builder(
      builder: (BuildContext context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => showPictureView(
              context,
              bytes: _png,
              p: light ? Palette.light : Palette.dark,
              t: t,
              title: 'Carrefour',
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() => savePictureForTests = null);

  for (final String lang in <String>['en', 'ar']) {
    for (final bool light in <bool>[false, true]) {
      testWidgets('the picture opens with Save and Cancel · $lang ${light ? 'light' : 'dark'}', (
        WidgetTester tester,
      ) async {
        final MoneyStrings t = MoneyStrings(lang);
        await tester.pumpWidget(_host(lang, light));
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        // The whole picture, not the tile, and the merchant as its title.
        expect(find.byType(InteractiveViewer), findsOneWidget);
        expect(find.text('Carrefour'), findsOneWidget);
        expect(find.text(t.save), findsOneWidget);
        expect(find.text(t.cancel), findsOneWidget);
        // Cancel closes it and saves nothing.
        await tester.tap(find.text(t.cancel));
        await tester.pumpAndSettle();
        expect(find.byType(InteractiveViewer), findsNothing);
      });
    }
  }

  testWidgets('Save hands the bytes to the device and closes', (
    WidgetTester tester,
  ) async {
    Uint8List? handed;
    savePictureForTests = (Uint8List bytes) async {
      handed = bytes;
      return null;
    };
    await tester.pumpWidget(_host('en', false));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(MoneyStrings('en').save));
    await tester.pumpAndSettle();
    expect(handed, isNotNull, reason: 'the picture never reached the device');
    expect(handed!.length, _png.length);
    expect(find.byType(InteractiveViewer), findsNothing);
  });

  testWidgets('a device that refuses says so and keeps the picture open', (
    WidgetTester tester,
  ) async {
    savePictureForTests = (Uint8List bytes) async => 'Permission denied';
    await tester.pumpWidget(_host('en', false));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(MoneyStrings('en').save));
    await tester.pumpAndSettle();
    expect(find.textContaining('Permission denied'), findsOneWidget);
    expect(
      find.byType(InteractiveViewer),
      findsOneWidget,
      reason: 'a refusal must not close the picture he was reading',
    );
  });
}
