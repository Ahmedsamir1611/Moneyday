/// The Analytics screen's three honest states.
///
/// A number, words when there is nothing, and the database's own sentence when
/// the read was refused. The one thing it must never do is draw a zero for a
/// read that did not happen.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin/analytics_screen.dart';
import 'package:admin/data.dart';
import 'package:admin/design/tokens.dart';
import 'package:admin/shell.dart';

Widget _wrap(Widget child) => MaterialApp(
      home: Scaffold(backgroundColor: Palette.dark.canvas, body: child),
    );

WebStats _stats() => WebStats(
      days: 7,
      hasAny: true,
      lastHit: DateTime(2026, 12, 29, 20, 25),
      loads: 12,
      visitors: 4,
      trials: 2,
      apks: 1,
      byHost: const <HostStats>[
        HostStats(host: 'moneyloops.pages.dev', loads: 9, visitors: 3, trials: 2, apks: 1),
        HostStats(host: 'moneyday-app.pages.dev', loads: 3, visitors: 1, trials: 0, apks: 0),
      ],
      hourly: const <HourStats>[HourStats(hour: 20, loads: 12, visitors: 4)],
      daily: const <DayStats>[
        DayStats(day: '2026-12-23', loads: 4, visitors: 2, trials: 0, apks: 0),
        DayStats(day: '2026-12-29', loads: 12, visitors: 4, trials: 2, apks: 1),
      ],
    );

void main() {
  testWidgets('the numbers the server returned are the numbers on screen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_wrap(AnalyticsScreen(
      p: Palette.dark,
      t: const T(false),
      read: (int days) async => _stats(),
    )));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('12'), findsWidgets, reason: 'opens');
    expect(find.text('4'), findsWidgets, reason: 'visitors');
    expect(find.text('2'), findsWidgets, reason: 'trials');
    expect(find.text('moneyloops.pages.dev'), findsOneWidget);
    expect(find.text('Hour by hour, today'), findsOneWidget);
    expect(find.text('Day by day'), findsOneWidget);
    expect(find.text('23/12'), findsOneWidget, reason: 'the window start');
    expect(find.text('29/12'), findsOneWidget, reason: 'the window end');
  });

  testWidgets('nothing recorded says so in words, not in zeros', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_wrap(AnalyticsScreen(
      p: Palette.dark,
      t: const T(false),
      read: (int days) async => WebStats.failed('', days),
    )));
    await tester.pump();

    expect(
      find.text('No visits recorded yet. The first visit will show here.'),
      findsOneWidget,
    );
    expect(find.text('0'), findsNothing, reason: 'a zero would be an invented number');
  });

  testWidgets('a refused read prints the database own words', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_wrap(AnalyticsScreen(
      p: Palette.dark,
      t: const T(false),
      read: (int days) async =>
          WebStats.failed('PostgrestException: permission denied for function', days),
    )));
    await tester.pump();

    expect(
      find.textContaining('permission denied for function'),
      findsOneWidget,
    );
    expect(find.text('0'), findsNothing);
  });
}
