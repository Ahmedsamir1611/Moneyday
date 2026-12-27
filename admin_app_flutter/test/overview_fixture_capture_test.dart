import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin/auth.dart';
import 'package:admin/data.dart';
import 'package:admin/main.dart';

/// Overview on the fixture numbers committed in test/fixtures/overview.json:
/// profiles count, active today, joined today, and a made-up release row.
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

  final Map<String, dynamic> raw =
      jsonDecode(File('test/fixtures/overview.json').readAsStringSync()) as Map<String, dynamic>;
  final OverviewData live = OverviewData(
    users: raw['users'] as int,
    activeToday: raw['activeToday'] as int,
    joinedToday: raw['joinedToday'] as int,
    releaseName: raw['releaseName'] as String,
    releaseCode: raw['releaseCode'] as int,
  );

  for (final (String name, bool ar, bool bright) in <(String, bool, bool)>[
    ('overview-fixture-dark', false, false),
    ('overview-fixture-ar-dark', true, false),
    ('overview-fixture-light', false, true),
  ]) {
    testWidgets(name, (WidgetTester tester) async {
      tester.view.physicalSize = const Size(728, 1600);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(AdminApp(
        ar: ar,
        forceBright: bright,
        fixedPhase: GatePhase.admin,
        overviewOverride: live,
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.runAsync(() async {
        await precacheImage(const AssetImage('assets/icon.png'), tester.element(find.byType(MaterialApp)));
      });
      await tester.pump();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
    });
  }
}
