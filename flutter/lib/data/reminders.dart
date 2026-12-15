import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// The daily logging nudge. Three fires inside his waking window, eleven in the
/// morning, three in the afternoon and seven in the evening: four hours apart,
/// and the last one leaves two hours before nine.
///
/// Scheduling is inexact (AndroidScheduleMode.inexactAllowWhileIdle) rather
/// than exact: exact alarms need a separate permission on recent Android and a
/// reminder that may land a few minutes late is worth more than one that needs
/// another grant to exist at all. The system keeps these across a reboot once
/// RECEIVE_BOOT_COMPLETED is in the manifest, which it is.
class Reminders {
  Reminders._();

  static const List<int> hours = <int>[11, 15, 19];
  static const int _baseId = 4100;
  static const String _channelId = 'daily-log';

  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();

  static bool _ready = false;
  static bool granted = false;
  static DateTime? nextDue;
  static String lastError = '';

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// Called once at startup. Nothing here can take the app down: every step is
  /// guarded, and a failure leaves [lastError] set for the page to show rather
  /// than throwing into the widget tree.
  static Future<void> init() async {
    if (kIsWeb) return;
    try {
      tzdata.initializeTimeZones();
      final TimezoneInfo info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (e) {
      lastError = 'timezone: $e';
      // A missing zone is not fatal: the default is used and reminders still
      // schedule, they just follow the device clock rather than a named zone.
    }
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(android: AndroidInitializationSettings('ic_stat_moneyday')),
      );
      _ready = true;
    } catch (e) {
      lastError = 'init: $e';
    }
    await refresh();
    if (granted) await scheduleAll();
  }

  static Future<void> refresh() async {
    if (kIsWeb || !_ready) return;
    try {
      granted = (await _android?.areNotificationsEnabled()) ?? false;
    } catch (_) {
      granted = false;
    }
    nextDue = nextFrom(DateTime.now());
  }

  /// The permission prompt, asked when he turns reminders on rather than at
  /// launch. Returns whether it is granted afterwards.
  static Future<bool> ask() async {
    if (kIsWeb || !_ready) return false;
    try {
      await _android?.requestNotificationsPermission();
    } catch (e) {
      lastError = 'permission: $e';
    }
    await refresh();
    if (granted) await scheduleAll();
    return granted;
  }

  static Future<void> scheduleAll() async {
    if (kIsWeb || !_ready) return;
    for (int i = 0; i < hours.length; i++) {
      final tz.TZDateTime when = nextTz(hours[i]);
      try {
        await _plugin.zonedSchedule(
          id: _baseId + i,
          title: 'Moneyday',
          body: 'Log today\'s spending while it is fresh.',
          scheduledDate: when,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              _channelId,
              'Daily logging',
              channelDescription: 'A nudge to log the day\'s spending.',
              importance: Importance.defaultImportance,
              priority: Priority.defaultPriority,
              icon: 'ic_stat_moneyday',
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.time,
        );
      } catch (e) {
        lastError = 'schedule: $e';
      }
    }
    nextDue = nextFrom(DateTime.now());
  }

  static Future<void> cancelAll() async {
    if (kIsWeb || !_ready) return;
    for (int i = 0; i < hours.length; i++) {
      try {
        await _plugin.cancel(id: _baseId + i);
      } catch (_) {}
    }
    nextDue = null;
  }

  /// The next fire at or after [now], across the three slots.
  static DateTime nextFrom(DateTime now) {
    for (final int h in hours) {
      final DateTime candidate = DateTime(now.year, now.month, now.day, h);
      if (candidate.isAfter(now)) return candidate;
    }
    return DateTime(now.year, now.month, now.day + 1, hours.first);
  }

  static tz.TZDateTime nextTz(int hour) {
    final tz.TZDateTime now = tz.TZDateTime.now(tz.local);
    tz.TZDateTime when = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour);
    if (!when.isAfter(now)) when = when.add(const Duration(days: 1));
    return when;
  }
}
