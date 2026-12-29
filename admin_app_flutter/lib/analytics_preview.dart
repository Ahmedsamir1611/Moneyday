/// A render harness for the Analytics screen, and nothing else.
///
/// It draws the real screen from sample numbers so the design can be looked at
/// before it is built into the app. Nothing here is published as the app: the
/// numbers below are made up, and the page says so at the top.
library;

import 'package:flutter/material.dart';

import 'analytics_screen.dart';
import 'data.dart';
import 'design/tokens.dart';
import 'shell.dart';

/// Made-up numbers with a shape: a quiet week, then a post that lands at 19:00.
WebStats _sample(int days) {
  final List<int> week = <int>[12, 18, 26, 21, 34, 58, 47];
  final List<int> visitorsWeek = <int>[9, 12, 17, 14, 22, 36, 31];
  final List<DayStats> daily = <DayStats>[
    for (int i = 0; i < days; i++)
      DayStats(
        day: '2026-12-${(23 + i).toString().padLeft(2, '0')}',
        loads: week[i % 7],
        visitors: visitorsWeek[i % 7],
        trials: (week[i % 7] / 8).floor(),
        apks: (week[i % 7] / 16).floor(),
      ),
  ];
  // Sums to 47, the day's opens below, so the two figures on the screen agree.
  const List<int> hours = <int>[
    0, 0, 0, 0, 0, 1, 1, 2, 3, 2, 1, 1,
    1, 1, 2, 2, 2, 3, 4, 9, 7, 3, 1, 1,
  ];
  final int loads = days == 1 ? 47 : (days == 7 ? 216 : 604);
  final int visitors = days == 1 ? 31 : (days == 7 ? 141 : 388);
  final int trials = days == 1 ? 6 : (days == 7 ? 27 : 71);
  final int apks = days == 1 ? 3 : (days == 7 ? 14 : 39);
  return WebStats(
    days: days,
    hasAny: true,
    lastHit: DateTime(2026, 12, 29, 21, 12),
    loads: loads,
    visitors: visitors,
    trials: trials,
    apks: apks,
    byHost: <HostStats>[
      HostStats(
        host: 'moneyloops.pages.dev',
        loads: (loads * 0.7).round(),
        visitors: (visitors * 0.71).round(),
        trials: (trials * 0.72).round(),
        apks: apks,
      ),
      HostStats(
        host: 'moneyday-app.pages.dev',
        loads: loads - (loads * 0.7).round(),
        visitors: visitors - (visitors * 0.71).round(),
        trials: trials - (trials * 0.72).round(),
        apks: 0,
      ),
    ],
    hourly: <HourStats>[
      for (int h = 0; h < 24; h++)
        HourStats(hour: h, loads: hours[h], visitors: (hours[h] * 0.66).round()),
    ],
    daily: days == 1 ? daily.sublist(daily.length - 1) : daily,
  );
}

void main() {
  final bool dark = Uri.base.queryParameters['theme'] == 'dark';
  final int days = int.tryParse(Uri.base.queryParameters['days'] ?? '1') ?? 1;
  runApp(_Preview(dark: dark, days: days));
}

class _Preview extends StatelessWidget {
  const _Preview({required this.dark, required this.days});
  final bool dark;
  final int days;

  @override
  Widget build(BuildContext context) {
    final Palette p = dark ? Palette.dark : Palette.light;
    final T t = const T(false);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: ColoredBox(
        color: dark ? const Color(0xFF000000) : const Color(0xFFEDEFF5),
        child: Center(
          child: Material(
            color: p.canvas,
            child: SizedBox(
            width: 364,
            child: Column(
              children: <Widget>[
                const SizedBox(height: 6),
                Container(
                  margin: const EdgeInsets.fromLTRB(6, 6, 6, 0),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: dark ? const Color(0xFF2A1F00) : const Color(0xFFFFF4D6),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'PREVIEW — SAMPLE NUMBERS, NOT REAL VISITS',
                    style: TextStyle(
                      fontSize: 9,
                      letterSpacing: 0.6,
                      fontWeight: FontWeight.w700,
                      color: dark ? const Color(0xFFFFD666) : const Color(0xFF6B4E00),
                    ),
                  ),
                ),
                Expanded(
                  child: AnalyticsScreen(
                    p: p,
                    t: t,
                    read: (int d) async => _sample(d),
                    startDays: days,
                    header: _Header(p: p, t: t),
                  ),
                ),
              ],
            ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The panel's own header card, copied from the shell so the render is the
/// screen as it appears in the app.
class _Header extends StatelessWidget {
  const _Header({required this.p, required this.t});
  final Palette p;
  final T t;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(Space.page, Space.s3, Space.page, 0),
      padding: const EdgeInsets.all(Space.s5),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment(-0.6, -1),
          end: Alignment(0.6, 1),
          colors: <Color>[kDeepAnchor, kNavy],
        ),
        borderRadius: BorderRadius.circular(Radii.hero),
      ),
      child: Row(
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(Radii.chip),
            child: Image.asset('assets/icon.png', width: 40, height: 40),
          ),
          const SizedBox(width: Space.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  t.analytics,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Moneyday',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.66), fontSize: 11.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
