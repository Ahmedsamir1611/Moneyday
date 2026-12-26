/// Captures of the admin shell at 364, the width his phone is.
///
///   flutter test test/shell_capture_test.dart --update-goldens
///
/// Writes test/goldens/*.png, one per screen, plus the light and Arabic
/// versions of Overview. The shell is shown with no data: every figure is a
/// dash, because nothing is wired yet and nothing is invented.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin/design/tokens.dart';
import 'package:admin/auth.dart';
import 'package:admin/main.dart';
import 'package:admin/shell.dart';

Future<void> _fonts() async {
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
  // The Material icon font ships with the SDK, not the app, so a golden test
  // has to load it or every icon is an empty square.
  final String iconFont = '${Platform.environment['FLUTTER_ROOT'] ?? '/home/sandbox/flutter'}'
      '/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  if (File(iconFont).existsSync()) {
    final FontLoader icons = FontLoader('MaterialIcons');
    icons.addFont(Future<ByteData>.value(
      ByteData.sublistView(File(iconFont).readAsBytesSync()),
    ));
    await icons.load();
  }

  for (final MapEntry<String, List<String>> e in faces.entries) {
    final FontLoader loader = FontLoader(e.key);
    for (final String path in e.value) {
      loader.addFont(Future<ByteData>.value(
        ByteData.sublistView(File(path).readAsBytesSync()),
      ));
    }
    await loader.load();
  }
}

Future<void> _shot(WidgetTester tester, Widget app, String name) async {
  await tester.binding.setSurfaceSize(const Size(364, 800));
  await tester.pumpWidget(app);
  await tester.pump(const Duration(milliseconds: 60));
  await tester.pump(const Duration(milliseconds: 400));
  // The mark is an asset image; let it decode before the shutter.
  await tester.runAsync(() async {
    final Element el = tester.element(find.byType(MaterialApp));
    await precacheImage(const AssetImage('assets/icon.png'), el);
  });
  await tester.pump(const Duration(milliseconds: 100));
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}

void main() {
  setUpAll(() async {
    await _fonts();
  });

  testWidgets('overview dark', (WidgetTester tester) async {
    await _shot(tester, const AdminApp(ar: false, forceBright: false, fixedPhase: GatePhase.admin), 'overview-dark');
  });

  testWidgets('overview light', (WidgetTester tester) async {
    await _shot(tester, const AdminApp(ar: false, forceBright: true, fixedPhase: GatePhase.admin), 'overview-light');
  });

  testWidgets('overview arabic', (WidgetTester tester) async {
    await _shot(tester, const AdminApp(ar: true, forceBright: false, fixedPhase: GatePhase.admin), 'overview-ar-dark');
  });

  testWidgets('users dark', (WidgetTester tester) async {
    await _shot(tester, const _At(1, ar: false, bright: false), 'users-dark');
  });

  testWidgets('releases dark', (WidgetTester tester) async {
    await _shot(tester, const _At(2, ar: false, bright: false), 'releases-dark');
  });

  testWidgets('settings dark', (WidgetTester tester) async {
    await _shot(tester, const _At(3, ar: false, bright: false), 'settings-dark');
  });

  testWidgets('activity dark', (WidgetTester tester) async {
    await _shot(tester, const _At(4, ar: false, bright: false), 'activity-dark');
  });
}

/// AdminApp with a chosen first tab, for the captures that are not Overview.
class _At extends StatelessWidget {
  const _At(this.index, {required this.ar, required this.bright});
  final int index;
  final bool ar;
  final bool bright;

  @override
  Widget build(BuildContext context) {
    final Palette p = bright ? Palette.light : Palette.dark;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: Locale(ar ? 'ar' : 'en'),
      supportedLocales: const <Locale>[Locale('en'), Locale('ar')],
      localizationsDelegates: const <LocalizationsDelegate<Object>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        useMaterial3: true,
        brightness: bright ? Brightness.light : Brightness.dark,
        scaffoldBackgroundColor: p.canvas,
        fontFamily: ar ? 'PlexArabic' : 'Plex',
        colorScheme: ColorScheme.fromSeed(
          seedColor: kAccent,
          brightness: bright ? Brightness.light : Brightness.dark,
        ).copyWith(surface: p.surface),
        splashFactory: NoSplash.splashFactory,
      ),
      home: AdminShell(ar: ar, initialIndex: index),
    );
  }
}
