import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin/activity_screen.dart';
import 'package:admin/design/tokens.dart';
import 'package:admin/settings_screen.dart';
import 'package:admin/shell.dart';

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

  final ConfigRow cfg = ConfigRow.from(
      (jsonDecode(File('test/fixtures/config.json').readAsStringSync()) as List<dynamic>).first
          as Map<String, dynamic>);
  final List<ActionRow> acts =
      (jsonDecode(File('test/fixtures/actions.json').readAsStringSync()) as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(ActionRow.from)
          .toList();

  Future<void> shoot(WidgetTester tester, Widget body, String name) async {
    tester.view.physicalSize = const Size(728, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(body);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
  }

  Widget wrap(Palette p, T t, Widget child) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          brightness: p.bright ? Brightness.light : Brightness.dark,
          scaffoldBackgroundColor: p.canvas,
          fontFamily: t.ar ? 'PlexArabic' : 'Plex',
        ),
        home: Scaffold(
          backgroundColor: p.canvas,
          body: SafeArea(
            child: Directionality(textDirection: t.dir, child: child),
          ),
        ),
      );

  for (final (String name, bool ar, bool bright) in <(String, bool, bool)>[
    ('settings-fixture-dark', false, false),
    ('settings-fixture-ar-dark', true, false),
    ('settings-fixture-light', false, true),
    ('activity-fixture-dark', false, false),
    ('activity-fixture-ar-dark', true, false),
  ]) {
    testWidgets(name, (WidgetTester tester) async {
      final Palette p = bright ? Palette.light : Palette.dark;
      final T t = T(ar);
      final Widget header = Padding(
        padding: const EdgeInsets.fromLTRB(Space.page, Space.s3, Space.page, 0),
        child: Text(name.startsWith('settings') ? t.settings : t.activity,
            style: TextStyle(color: p.ink, fontSize: 22, fontWeight: FontWeight.w600)),
      );
      final Widget body = name.startsWith('settings')
          ? SettingsScreen(p: p, t: t, read: () async => (cfg, null), save: (ConfigRow _) async => null, header: header)
          : ActivityScreen(p: p, t: t, read: () async => (acts, null), header: header);
      await shoot(tester, wrap(p, t, body), name);
    });
  }
}
