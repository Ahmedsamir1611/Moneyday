import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin/data.dart';
import 'package:admin/design/tokens.dart';
import 'package:admin/releases_screen.dart';
import 'package:admin/shell.dart';

/// Releases drawn from the fixture rows committed in
/// test/fixtures/releases.json, through the real screen.
Future<void> _loadFonts() async {
  final String root = Platform.environment['FLUTTER_ROOT'] ?? '';
  Future<void> load(String family, String path) async {
    final File f = File(path);
    if (!f.existsSync()) return;
    final FontLoader loader = FontLoader(family)
      ..addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
    await loader.load();
  }

  await load('Plex', 'assets/fonts/IBMPlexSans-Regular.ttf');
  await load('Plex', 'assets/fonts/IBMPlexSans-Medium.ttf');
  await load('Plex', 'assets/fonts/IBMPlexSans-SemiBold.ttf');
  await load('PlexArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
  await load('PlexArabic', 'assets/fonts/IBMPlexSansArabic-SemiBold.ttf');
  await load('MaterialIcons', '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
}

void main() {
  setUpAll(_loadFonts);

  final List<ReleaseRow> rows =
      (jsonDecode(File('test/fixtures/releases.json').readAsStringSync()) as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(ReleaseRow.from)
          .toList();

  for (final (String name, bool ar, bool bright) in <(String, bool, bool)>[
    ('releases-fixture-dark', false, false),
    ('releases-fixture-ar-dark', true, false),
    ('releases-fixture-light', false, true),
  ]) {
    testWidgets('releases $name', (WidgetTester tester) async {
      final Palette p = bright ? Palette.light : Palette.dark;
      final T t = T(ar);
      tester.view.physicalSize = const Size(728, 1600);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          brightness: bright ? Brightness.light : Brightness.dark,
          scaffoldBackgroundColor: p.canvas,
          fontFamily: ar ? 'PlexArabic' : 'Plex',
        ),
        home: Scaffold(
          backgroundColor: p.canvas,
          body: SafeArea(
            child: Directionality(
              textDirection: t.dir,
              child: ReleasesScreen(
                p: p,
                t: t,
                read: () async => (rows, null),
                publish: ({
                  required String versionName,
                  required int versionCode,
                  required Uint8List bytes,
                  String? notesEn,
                  String? notesAr,
                  void Function(String step)? onStep,
                }) async =>
                    null,
                header: Padding(
                  padding: const EdgeInsets.fromLTRB(Space.page, Space.s3, Space.page, 0),
                  child: Text(t.releases,
                      style: TextStyle(color: p.ink, fontSize: 22, fontWeight: FontWeight.w600)),
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
    });
  }
}
