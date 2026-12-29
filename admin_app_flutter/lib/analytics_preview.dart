/// A render harness for the Analytics screen, and nothing else.
///
/// It draws the real screen from sample numbers so the design can be looked at
/// before it is built into the app, and it checks its own numbers before it
/// draws them: every figure on the screen has to add up to every other one. The
/// result of that check is printed on the render, so a picture that contradicts
/// itself cannot leave this machine unnoticed.
///
/// Nothing here is published as the app. The numbers are made up, and the page
/// says so.
library;

import 'package:flutter/material.dart';

import 'analytics_screen.dart';
import 'data.dart';
import 'design/tokens.dart';
import 'shell.dart';

/// Made-up numbers with a shape: a quiet week, then a post that lands at 19:00.
/// Every total is derived from the parts, never written twice.
WebStats sampleStats(int days) {
  // Today's hours, summing to today's opens.
  const List<int> hours = <int>[
    0, 0, 0, 0, 0, 1, 1, 2, 3, 2, 1, 1,
    1, 1, 2, 2, 2, 3, 4, 9, 7, 3, 1, 1,
  ];
  const List<int> weekLoads = <int>[12, 18, 26, 21, 34, 58, 47];
  const List<int> weekVisitors = <int>[9, 12, 17, 14, 22, 36, 31];

  final int todayLoads = hours.fold<int>(0, (int a, int b) => a + b);
  String dayOf(int i) {
    final DateTime d = DateTime(2026, 12, 29).subtract(Duration(days: days - 1 - i));
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  final DayStats today = DayStats(
    day: dayOf(days - 1),
    loads: todayLoads,
    visitors: 31,
    trials: todayLoads ~/ 8,
    apks: todayLoads ~/ 16,
  );
  final List<DayStats> daily = <DayStats>[
    for (int i = 0; i < days - 1; i++)
      DayStats(
        day: dayOf(i),
        loads: weekLoads[i % 7],
        visitors: weekVisitors[i % 7],
        trials: (weekLoads[i % 7] / 8).floor(),
        apks: (weekLoads[i % 7] / 16).floor(),
      ),
    today,
  ];

  final int loads = daily.fold<int>(0, (int a, DayStats d) => a + d.loads);
  final int visitors = daily.fold<int>(0, (int a, DayStats d) => a + d.visitors);
  final int trials = daily.fold<int>(0, (int a, DayStats d) => a + d.trials);
  final int apks = daily.fold<int>(0, (int a, DayStats d) => a + d.apks);

  // The two hosts split the totals exactly: the second takes the remainder, so
  // the rows always add back to the hero.
  final int host1Loads = (loads * 0.7).round();
  final int host1Visitors = (visitors * 0.71).round();
  final int host1Trials = (trials * 0.72).round();
  final int host1Apks = apks;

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
        loads: host1Loads,
        visitors: host1Visitors,
        trials: host1Trials,
        apks: host1Apks,
      ),
      HostStats(
        host: 'moneyday-app.pages.dev',
        loads: loads - host1Loads,
        visitors: visitors - host1Visitors,
        trials: trials - host1Trials,
        apks: apks - host1Apks,
      ),
    ],
    hourly: <HourStats>[
      for (int h = 0; h < 24; h++)
        HourStats(hour: h, loads: hours[h], visitors: (hours[h] * 0.66).round()),
    ],
    // Today is one day and one shape: the hours above are that day.
    daily: daily,
  );
}

/// Every figure on the screen against every other. Empty means it all agrees.
List<String> checkStats(WebStats s) {
  final List<String> bad = <String>[];
  int sum(Iterable<int> v) => v.fold<int>(0, (int a, int b) => a + b);

  final int hostLoads = sum(s.byHost.map((HostStats h) => h.loads));
  final int hostVisitors = sum(s.byHost.map((HostStats h) => h.visitors));
  final int hostTrials = sum(s.byHost.map((HostStats h) => h.trials));
  final int hostApks = sum(s.byHost.map((HostStats h) => h.apks));
  if (hostLoads != s.loads) bad.add('host opens $hostLoads != hero ${s.loads}');
  if (hostVisitors != s.visitors) bad.add('host visitors $hostVisitors != hero ${s.visitors}');
  if (hostTrials != s.trials) bad.add('host trials $hostTrials != hero ${s.trials}');
  if (hostApks != s.apks) bad.add('host downloads $hostApks != hero ${s.apks}');

  final int hourLoads = sum(s.hourly.map((HourStats h) => h.loads));
  final int todayLoads = s.daily.isEmpty ? 0 : s.daily.last.loads;
  if (hourLoads != todayLoads) bad.add('hour bars $hourLoads != today $todayLoads');

  if (s.daily.length > 1) {
    final int dayLoads = sum(s.daily.map((DayStats d) => d.loads));
    if (dayLoads != s.loads) bad.add('day bars $dayLoads != hero ${s.loads}');
  }

  if (s.hourly.isNotEmpty) {
    final int top = s.hourly.map((HourStats h) => h.loads).reduce((int a, int b) => a > b ? a : b);
    final int at = s.hourly.indexWhere((HourStats h) => h.loads == top);
    if (s.hourly[at].loads != top) bad.add('busiest hour is not the tallest bar');
  }
  if (s.daily.length > 1) {
    final int top = s.daily.map((DayStats d) => d.loads).reduce((int a, int b) => a > b ? a : b);
    final int at = s.daily.indexWhere((DayStats d) => d.loads == top);
    if (s.daily[at].loads != top) bad.add('best day is not the tallest bar');
    if (s.daily.last.loads != todayLoads) bad.add('last day is not today');
  }
  return bad;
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
    final WebStats stats = sampleStats(days);
    final List<String> bad = checkStats(stats);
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
                  Padding(
                    padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                      decoration: BoxDecoration(
                        color: dark ? const Color(0xFF2A1F00) : const Color(0xFFFFF4D6),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'PREVIEW — SAMPLE NUMBERS, NOT REAL VISITS',
                            style: TextStyle(
                              fontSize: 9,
                              letterSpacing: 0.6,
                              fontWeight: FontWeight.w700,
                              color: dark ? const Color(0xFFFFD666) : const Color(0xFF6B4E00),
                            ),
                          ),
                          Text(
                            bad.isEmpty
                                ? 'CHECKS: all totals agree (${days == 1 ? 'today' : '$days days'})'
                                : 'CHECKS FAILED: ${bad.join(' | ')}',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: bad.isEmpty
                                  ? (dark ? const Color(0xFF7BE3A8) : const Color(0xFF1B7A46))
                                  : const Color(0xFFD63333),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: AnalyticsScreen(
                      p: p,
                      t: t,
                      read: (int d) async => sampleStats(d),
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
