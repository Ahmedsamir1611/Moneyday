/// The render harness's own numbers, checked as text.
///
/// Every figure on the Analytics screen has to add up to every other one, for
/// each of the three windows and for both themes (which share one sample).
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:admin/analytics_preview.dart';
import 'package:admin/data.dart';

void main() {
  for (final int days in <int>[1, 7, 30]) {
    test('the sample for $days day(s) reconciles', () {
      final WebStats s = sampleStats(days);
      final List<String> bad = checkStats(s);
      final int hostLoads = s.byHost.fold<int>(0, (int a, HostStats h) => a + h.loads);
      final int hourLoads = s.hourly.fold<int>(0, (int a, HourStats h) => a + h.loads);
      final int dayLoads = s.daily.fold<int>(0, (int a, DayStats d) => a + d.loads);
      final int busiest = s.hourly
          .map((HourStats h) => h.loads)
          .reduce((int a, int b) => a > b ? a : b);
      final int busiestHour = s.hourly.firstWhere((HourStats h) => h.loads == busiest).hour;
      // ignore: avoid_print
      print('days=$days hero=${s.loads} opens, ${s.visitors} visitors, '
          '${s.trials} trials, ${s.apks} downloads | hosts=$hostLoads | '
          'hours=$hourLoads | days=$dayLoads | busiest=$busiestHour:00 | '
          'checks=${bad.isEmpty ? 'PASS' : 'FAIL $bad'}');
      expect(bad, isEmpty, reason: 'every total agrees with every other');
    });
  }
}
