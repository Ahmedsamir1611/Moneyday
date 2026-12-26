import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin/auth.dart';
import 'package:admin/main.dart';

/// Captures of the gate: the sign-in screen and the refusal. The gate is
/// frozen at a phase so nothing touches the network.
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

Future<void> _shoot(WidgetTester tester, Widget app, String name) async {
  tester.view.physicalSize = const Size(728, 1600);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
  await tester.runAsync(() async {
    await precacheImage(const AssetImage('assets/icon.png'), tester.element(find.byType(MaterialApp)));
    await precacheImage(const AssetImage('assets/google_g.png'), tester.element(find.byType(MaterialApp)));
  });
  await tester.pump(const Duration(milliseconds: 300));
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('gate sign-in dark', (WidgetTester tester) async {
    await _shoot(tester, const AdminApp(fixedPhase: GatePhase.signedOut, forceBright: false), 'gate-signin-dark');
  });

  testWidgets('gate sign-in arabic dark', (WidgetTester tester) async {
    await _shoot(tester, const AdminApp(fixedPhase: GatePhase.signedOut, forceBright: false, ar: true), 'gate-signin-ar-dark');
  });

  testWidgets('gate not admin dark', (WidgetTester tester) async {
    await _shoot(tester, const AdminApp(fixedPhase: GatePhase.notAdmin, forceBright: false), 'gate-notadmin-dark');
  });

  testWidgets('gate sign-in light', (WidgetTester tester) async {
    await _shoot(tester, const AdminApp(fixedPhase: GatePhase.signedOut, forceBright: true), 'gate-signin-light');
  });

  testWidgets('gate sign-in busy dark', (WidgetTester tester) async {
    await _shoot(tester, const AdminApp(fixedPhase: GatePhase.signedOut, forceBright: false, busyButton: true), 'gate-signin-busy-dark');
  });

  testWidgets('gate sign-in busy arabic', (WidgetTester tester) async {
    await _shoot(tester, const AdminApp(fixedPhase: GatePhase.signedOut, forceBright: false, ar: true, busyButton: true), 'gate-signin-busy-ar-dark');
  });
}
