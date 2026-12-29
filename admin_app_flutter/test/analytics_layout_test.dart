/// The two things that were wrong on the phone rather than in the render.
///
/// 1. The host names were cut to three letters at 364. They must be drawn whole.
/// 2. The charts must draw whatever the table holds, including a day with five
///    hits, rather than an empty frame or a shape that lies about it.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin/analytics_screen.dart';
import 'package:admin/data.dart';
import 'package:admin/design/tokens.dart';
import 'package:admin/shell.dart';

/// The app's own face, so a width measured here is a width on his phone and not
/// the test environment's square placeholder glyphs.
Future<void> _loadPlex() async {
  final FontLoader loader = FontLoader('Plex');
  for (final String f in <String>[
    'assets/fonts/IBMPlexSans-Regular.ttf',
    'assets/fonts/IBMPlexSans-SemiBold.ttf',
  ]) {
    final Uint8List bytes = await File(f).readAsBytes();
    loader.addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

Widget _phone(Widget child) => MaterialApp(
      theme: ThemeData(fontFamily: 'Plex'),
      home: MediaQuery(
        data: const MediaQueryData(size: Size(364, 900)),
        child: Material(
          color: Palette.dark.canvas,
          child: SizedBox(width: 364, height: 900, child: child),
        ),
      ),
    );

WebStats _thin() => const WebStats(
      days: 1,
      hasAny: true,
      lastHit: null,
      loads: 5,
      visitors: 2,
      trials: 1,
      apks: 0,
      byHost: <HostStats>[
        HostStats(host: 'moneyloops.pages.dev', loads: 4, visitors: 2, trials: 1, apks: 0),
        HostStats(host: 'moneyday-app.pages.dev', loads: 1, visitors: 1, trials: 0, apks: 0),
      ],
      hourly: <HourStats>[
        HourStats(hour: 20, loads: 4, visitors: 2),
        HourStats(hour: 21, loads: 1, visitors: 1),
      ],
      daily: <DayStats>[
        DayStats(day: '2026-12-29', loads: 5, visitors: 2, trials: 1, apks: 0),
      ],
    );

void main() {
  setUpAll(_loadPlex);

  testWidgets('both host names are drawn whole at 364', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(364, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_phone(AnalyticsScreen(
      p: Palette.dark,
      t: const T(false),
      read: (int d) async => _thin(),
    )));
    await tester.pump();

    for (final String host in <String>['moneyloops.pages.dev', 'moneyday-app.pages.dev']) {
      final Finder f = find.text(host);
      expect(f, findsOneWidget, reason: '$host is drawn');
      final RenderParagraph para = tester.renderObject<RenderParagraph>(f);
      final double needed = para.getMaxIntrinsicWidth(double.infinity);
      expect(
        para.size.width + 0.5,
        greaterThanOrEqualTo(needed),
        reason: '$host needs $needed px and is drawn in ${para.size.width}',
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('a day with five hits draws five hits, in two bars', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(364, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_phone(AnalyticsScreen(
      p: Palette.dark,
      t: const T(false),
      read: (int d) async => _thin(),
    )));
    await tester.pump();

    expect(find.text('5'), findsWidgets, reason: 'the day total is five opens');
    expect(find.text('Busiest 20:00'), findsOneWidget, reason: 'the busiest hour is the one with four');
    // Twenty-four bars are drawn; the two with hits are the tallest, the rest
    // are the stub, so the shape is five hits in two bars and nothing invented.
    final List<FractionallySizedBox> bars = tester
        .widgetList<FractionallySizedBox>(find.byType(FractionallySizedBox))
        .where((FractionallySizedBox b) => b.heightFactor != null)
        .toList();
    expect(bars.length, greaterThanOrEqualTo(24));
    final List<double> heights = bars.map((FractionallySizedBox b) => b.heightFactor!).toList();
    expect(heights.where((double h) => h == 1.0).length, 1, reason: 'one tallest bar');
    expect(heights.where((double h) => h > 0.2 && h < 0.3).length, 1, reason: 'one bar at a fifth');
    expect(heights.where((double h) => h <= 0.05).length, greaterThanOrEqualTo(22),
        reason: 'the empty hours are stubs, not invented values');
    expect(tester.takeException(), isNull);
  });
}
