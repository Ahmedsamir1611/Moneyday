import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin/data.dart';
import 'package:admin/design/tokens.dart';
import 'package:admin/shell.dart';
import 'package:admin/users_screen.dart';

/// The Users screen drawn from the fixture rows committed in
/// test/fixtures/users.json. Nothing here comes from a real account: the names,
/// emails and dates are made up, so the picture can be committed and compared
/// like any other golden.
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

  final List<Map<String, dynamic>> raw =
      (jsonDecode(File('test/fixtures/users.json').readAsStringSync()) as List<dynamic>)
          .cast<Map<String, dynamic>>();
  final List<UserRow> rows = raw
      .where((Map<String, dynamic> m) => !(m['email'] as String).startsWith('capture-'))
      .map(UserRow.from)
      .toList();

  Future<UserPage> read({int offset = 0, int limit = 30, String query = ''}) async {
    final String q = query.trim().toLowerCase();
    final List<UserRow> hit = q.isEmpty
        ? rows
        : rows
            .where((UserRow r) =>
                r.email.toLowerCase().contains(q) || r.name.toLowerCase().contains(q))
            .toList();
    return UserPage(hit, false);
  }

  for (final (String name, bool ar, bool bright) in <(String, bool, bool)>[
    ('users-fixture-dark', false, false),
    ('users-fixture-ar-dark', true, false),
    ('users-fixture-light', false, true),
  ]) {
    testWidgets('users $name', (WidgetTester tester) async {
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
              child: UsersScreen(
                p: p,
                t: t,
                read: read,
                meId: 'ef6cdbd9-74b2-403e-9a35-23cedbf67a61',
                write: (String id, {bool? disabled, bool? admin}) async => null,
                header: Padding(
                  padding: const EdgeInsets.fromLTRB(Space.page, Space.s3, Space.page, 0),
                  child: Text(t.users,
                      style: TextStyle(color: p.ink, fontSize: 22, fontWeight: FontWeight.w600)),
                ),
              ),
            ),
          ),
        ),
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
