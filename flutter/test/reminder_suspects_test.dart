/// Three suspicions about reminders, each as a test: a zone that fails to
/// resolve, a bill schedule cancelled when the plugin is not ready, and the
/// "next reminder" time disagreeing with what is actually scheduled.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/reminders.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(tzdata.initializeTimeZones);

  test('a zone that will not resolve falls back to the device offset, not UTC',
      () {
    // The device is two hours ahead of UTC and the zone identifier is one the
    // database does not know.
    final tz.Location loc = Reminders.locationFor('Not/AZone', offset: const Duration(hours: 2));
    expect(loc.currentTimeZone.offset, const Duration(hours: 2),
        reason: 'a failed zone must follow the device clock, not UTC');
  });

  test('a known zone is used as it is', () {
    final tz.Location loc = Reminders.locationFor('Africa/Cairo', offset: const Duration(hours: 2));
    expect(loc.name, 'Africa/Cairo');
  });

  test('bills are not cancelled when nothing can be scheduled', () async {
    // With the plugin not ready, syncBills must leave the existing schedules
    // alone rather than cancelling them and then returning.
    final int before = Reminders.billCancels;
    await Reminders.syncBills(<Bill>[], lang: 'en');
    expect(Reminders.billCancels, before,
        reason: 'nothing may be cancelled when the plugin cannot schedule');
  });

  test('the next reminder shown is the next reminder scheduled', () {
    tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
    final DateTime now = DateTime.now();
    final DateTime shown = Reminders.nextDueFrom(now);
    final tz.TZDateTime first = Reminders.nextTz(Reminders.hours.first);
    expect(shown.hour, first.hour,
        reason: 'the page must show the hour the phone will actually fire');
  });
}
