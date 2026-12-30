import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'applock.dart';
import 'installment.dart';
import 'format.dart';
import 'models.dart';
import 'period.dart';

/// The daily logging nudge. Three fires inside his waking window, eleven in the
/// morning, three in the afternoon and seven in the evening: four hours apart,
/// and the last one leaves two hours before nine.
///
/// Scheduling is inexact (AndroidScheduleMode.inexactAllowWhileIdle) rather
/// than exact: exact alarms need a separate permission on recent Android and a
/// reminder that may land a few minutes late is worth more than one that needs
/// another grant to exist at all. The system keeps these across a reboot once
/// RECEIVE_BOOT_COMPLETED is in the manifest, which it is.
/// One scheduled bill notice: what it says, and the moment it says it.
class BillNotice {
  const BillNotice({
    required this.id,
    required this.when,
    required this.title,
    required this.body,
  });
  final int id;
  final DateTime when;
  final String title;
  final String body;
}

class Reminders {
  Reminders._();

  /// The every-four-hours nudge to log spending, inside his own window: 11:00
  /// to 21:00, so 11, 15 and 19 and nothing overnight.
  static const List<int> hours = <int>[11, 15, 19];

  /// The hour a bill speaks up on its due date, and again the next morning if
  /// it is still unpaid.
  static const int billHour = 9;
  static const int _billBase = 4300;
  static const int _billSlots = 100;

  /// The installment family: its own id base and its own slots, so adding it
  /// cannot move a bill's slot or a daily nudge's. Three days before a payment
  /// is due, at the same morning hour bills use.
  static const int _installmentBase = 4400;
  static const int _installmentSlots = 100;
  static const int installmentLeadDays = 3;
  static const int _baseId = 4100;
  static const String _channelId = 'daily-log';

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static bool _ready = false;
  static bool granted = false;

  /// Whether Android will still show the permission prompt. Once he has refused
  /// twice it stops asking, and a button that asks again does nothing at all;
  /// this is what lets the page offer the system settings page instead.
  static bool canAsk = true;

  /// The phone side of the notification permission, answered by MainActivity.
  static const MethodChannel _notify = MethodChannel('moneyday/notify');
  static DateTime? nextDue;

  /// How many bill slots have been cancelled. A counter rather than a log: it
  /// lets a test prove that nothing is cancelled when nothing can be scheduled.
  static int billCancels = 0;
  static String lastError = '';

  static AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// Called once at startup. Nothing here can take the app down: every step is
  /// guarded, and a failure leaves [lastError] set for the page to show rather
  /// than throwing into the widget tree.
  /// The daily nudge, in the language the app is in. Notification text is the
  /// one place he meets the app without its own screens, so it follows the
  /// same language as everything else.
  static String dailyTitle(String lang) =>
      lang == 'ar' ? 'موني داي' : 'Moneyday';

  static String dailyBody(String lang) => lang == 'ar'
      ? 'سجّل مصاريف النهاردة وهي لسه في دماغك.'
      : 'Log today\'s spending while it is fresh.';

  static Future<void> init({String lang = 'en'}) async {
    if (kIsWeb) return;
    try {
      tzdata.initializeTimeZones();
      final TimezoneInfo info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(
        locationFor(info.identifier, offset: DateTime.now().timeZoneOffset),
      );
    } catch (e) {
      lastError = 'timezone: $e';
      // A missing zone is not fatal: the default is used and reminders still
      // schedule, they just follow the device clock rather than a named zone.
    }
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_moneyday'),
        ),
      );
      _ready = true;
    } catch (e) {
      lastError = 'init: $e';
    }
    await refresh();
    if (granted) await scheduleAll(lang: lang);
  }

  /// The zone to schedule in. A name the database knows is used as it is; a
  /// name it does not know, or none at all, becomes a fixed offset taken from
  /// the device clock - so a failed lookup still fires at the right local hour
  /// instead of silently firing on UTC.
  static tz.Location locationFor(String id, {required Duration offset}) {
    try {
      return tz.getLocation(id);
    } catch (_) {
      return tz.Location('device-offset', <int>[0], <int>[0], <tz.TimeZone>[
        tz.TimeZone(offset, isDst: false, abbreviation: 'local'),
      ]);
    }
  }

  /// The next reminder as the phone will fire it: read from the zone the
  /// schedules are built in, not from the device clock, so the time the page
  /// shows is the time that buzzes.
  static DateTime nextDueFrom(DateTime now) {
    final tz.TZDateTime local = tz.TZDateTime.from(now, tz.local);
    for (final int h in hours) {
      final tz.TZDateTime candidate = tz.TZDateTime(
        tz.local,
        local.year,
        local.month,
        local.day,
        h,
      );
      if (candidate.isAfter(local)) {
        return DateTime(candidate.year, candidate.month, candidate.day, h);
      }
    }
    final tz.TZDateTime tomorrow = tz.TZDateTime(
      tz.local,
      local.year,
      local.month,
      local.day + 1,
      hours.first,
    );
    return DateTime(tomorrow.year, tomorrow.month, tomorrow.day, hours.first);
  }

  static Future<void> refresh() async {
    if (kIsWeb) return;
    // The phone's own answer first: it knows both whether notifications are
    // allowed and whether it will still show the prompt.
    try {
      final Map<Object?, Object?>? state = await _notify
          .invokeMapMethod<Object?, Object?>('state');
      if (state != null) {
        granted = state['granted'] == true;
        canAsk = state['canAsk'] == true;
      }
    } catch (e) {
      lastError = 'state: $e';
      try {
        granted = (await _android?.areNotificationsEnabled()) ?? false;
      } catch (_) {
        granted = false;
      }
    }
    nextDue = nextDueFrom(DateTime.now());
  }

  /// The system page where he can allow notifications himself, used when
  /// Android has stopped asking.
  static Future<void> openSystemSettings() async {
    if (kIsWeb) return;
    try {
      await _notify.invokeMethod<bool>('openSettings');
    } catch (e) {
      lastError = 'settings: $e';
    }
  }

  /// The permission prompt, asked when he turns reminders on rather than at
  /// launch. Returns whether it is granted afterwards.
  static Future<bool> ask({String lang = 'en'}) async {
    if (kIsWeb) return false;
    // A failed initialisation used to end here with no prompt and no message,
    // which is a button that does nothing. Try once more, then ask anyway: if
    // the channel is broken the error is kept and shown on the page.
    if (!_ready) await init(lang: lang);
    lastError = '';
    try {
      await _android?.requestNotificationsPermission();
    } catch (e) {
      lastError = 'permission: $e';
    }
    await refresh();
    if (granted) await scheduleAll(lang: lang);
    return granted;
  }

  static Future<void> scheduleAll({String lang = 'en'}) async {
    if (kIsWeb || !_ready) return;
    for (int i = 0; i < hours.length; i++) {
      final tz.TZDateTime when = nextTz(hours[i]);
      try {
        await _plugin.zonedSchedule(
          id: _baseId + i,
          title: dailyTitle(lang),
          body: dailyBody(lang),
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
    nextDue = nextDueFrom(DateTime.now());
  }

  /// One notice per bill: on its due date at [billHour], or - if that moment
  /// has already gone by and it is still unpaid - once the next morning. Never
  /// a stream: an unpaid bill that has had its morning nudge says nothing more
  /// until it falls due again next month.
  static List<BillNotice> billNotices(
    List<Bill> bills,
    DateTime now, {
    String lang = 'en',
    int monthStart = 1,
  }) {
    final bool ar = lang == 'ar';
    final String today =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    // The period today falls in, not its calendar month: with a month that
    // starts on the 25th, 21 December belongs to the period named November.
    final String month = periodKeyOfDate(today, monthStart);
    final List<BillNotice> out = <BillNotice>[];
    int slot = 0;
    for (final Bill b in bills) {
      if (b.paused || b.skippedMonth == month || b.isPaidFor(month)) continue;
      // A bill that has not started, or has ended, says nothing at all.
      if (!b.activeIn(month)) continue;
      final String due = b.dueIn(month, startDay: monthStart);
      final DateTime dueDay = DateTime(
        int.parse(due.substring(0, 4)),
        int.parse(due.substring(5, 7)),
        int.parse(due.substring(8, 10)),
      );
      final DateTime dueAt = DateTime(
        dueDay.year,
        dueDay.month,
        dueDay.day,
        billHour,
      );
      DateTime when;
      String title;
      String body;
      final String amount = money(b.amount);
      // At exactly the bill hour the notice is still due today: opening the app
      // at 09:00 must not turn today's notice into tomorrow's "was due
      // yesterday".
      if (!dueAt.isBefore(now)) {
        when = dueAt;
        title = ar ? 'فاتورة مستحقة النهاردة' : 'Bill due today';
        body = ar
            ? '${b.name} · $amount مستحقة النهاردة.'
            : '${b.name} · $amount is due today.';
      } else {
        // Its hour has gone. One nudge the next morning, and then quiet.
        final DateTime morning = DateTime(
          dueDay.year,
          dueDay.month,
          dueDay.day + 1,
          billHour,
        );
        if (!morning.isAfter(now)) continue;
        when = morning;
        title = ar ? 'فاتورة لسه متدفعتش' : 'A bill is still unpaid';
        body = ar
            ? '${b.name} · $amount كانت مستحقة امبارح.'
            : '${b.name} · $amount was due yesterday.';
      }
      out.add(
        BillNotice(id: _billBase + slot, when: when, title: title, body: body),
      );
      slot++;
      if (slot >= _billSlots) break;
    }
    return out;
  }

  /// Schedules what [billNotices] says, replacing whatever was there. Safe to
  /// call on every bill change: the old slots are cancelled first.
  static Future<void> syncBills(
    List<Bill> bills, {
    String lang = 'en',
    int monthStart = 1,
  }) async {
    if (kIsWeb) return;
    // The guard comes first: cancelling before knowing whether anything can be
    // scheduled left every bill silent with no error recorded.
    if (!_ready) return;
    for (int i = 0; i < _billSlots; i++) {
      try {
        await _plugin.cancel(id: _billBase + i);
        billCancels++;
      } catch (_) {}
    }
    for (final BillNotice n in billNotices(
      bills,
      DateTime.now(),
      lang: lang,
      monthStart: monthStart,
    )) {
      final tz.TZDateTime when = tz.TZDateTime(
        tz.local,
        n.when.year,
        n.when.month,
        n.when.day,
        n.when.hour,
      );
      try {
        await _plugin.zonedSchedule(
          id: n.id,
          title: n.title,
          body: n.body,
          scheduledDate: when,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'bills',
              'Bills',
              channelDescription: 'A bill on the day it is due.',
              importance: Importance.high,
              priority: Priority.high,
              icon: 'ic_stat_moneyday',
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      } catch (e) {
        lastError = 'bill schedule: $e';
      }
    }
  }

  /// One notice per plan: three days before its next unpaid payment, at
  /// [billHour]. If that morning has already gone by but the payment has not,
  /// the notice moves to the next morning; a payment already past its date gets
  /// one overdue nudge and then the plan stays quiet until the next one. Never
  /// a stream, and never a notice for a payment already paid.
  static List<BillNotice> installmentNotices(
    List<Installment> plans,
    DateTime now, {
    String lang = 'en',
  }) {
    final bool ar = lang == 'ar';
    final List<BillNotice> out = <BillNotice>[];
    int slot = 0;
    for (final Installment plan in plans) {
      if (plan.paused || plan.done) continue;
      final InstallmentPayment? next = plan.next();
      if (next == null) continue;
      final List<String> parts = next.month.split('-');
      final int y = int.tryParse(parts.first) ?? now.year;
      final int m = int.tryParse(parts.length > 1 ? parts[1] : '1') ?? 1;
      final DateTime dueDay = DateTime(y, m, next.day);
      final DateTime dueAt = DateTime(dueDay.year, dueDay.month, dueDay.day, billHour);
      final DateTime lead = DateTime(dueDay.year, dueDay.month, dueDay.day - installmentLeadDays, billHour);
      final DateTime tomorrow = DateTime(now.year, now.month, now.day + 1, billHour);

      DateTime when;
      String title;
      String body;
      final String amount = money(next.amount);
      if (dueAt.isBefore(now)) {
        // Past its date and still unpaid: one morning nudge, then quiet.
        if (!tomorrow.isAfter(now)) continue;
        when = tomorrow;
        title = ar ? 'قسط لسه متدفعش' : 'An installment is unpaid';
        body = ar
            ? '${plan.name} · $amount كان مستحق يوم ${next.day}.'
            : '${plan.name} · $amount was due on day ${next.day}.';
      } else if (!lead.isBefore(now)) {
        when = lead;
        title = ar ? 'قسط قبل ميعاده' : 'An installment is coming';
        body = ar
            ? '${plan.name} · $amount مستحق يوم ${next.day}، فاضل $installmentLeadDays أيام.'
            : '${plan.name} · $amount is due on day ${next.day}, in $installmentLeadDays days.';
      } else {
        // The lead morning has gone and the payment is still ahead: one nudge
        // on the next morning rather than silence.
        when = tomorrow;
        title = ar ? 'قسط قرب' : 'An installment is close';
        body = ar
            ? '${plan.name} · $amount مستحق يوم ${next.day}.'
            : '${plan.name} · $amount is due on day ${next.day}.';
      }
      out.add(BillNotice(id: _installmentBase + slot, when: when, title: title, body: body));
      slot++;
      if (slot >= _installmentSlots) break;
    }
    return out;
  }

  /// Schedules what [installmentNotices] says, replacing whatever was there.
  /// Its slots are its own, so cancelling them cannot touch a bill's.
  static Future<void> syncInstallments(
    List<Installment> plans, {
    String lang = 'en',
  }) async {
    if (kIsWeb) return;
    if (!_ready) return;
    for (int i = 0; i < _installmentSlots; i++) {
      try {
        await _plugin.cancel(id: _installmentBase + i);
      } catch (_) {}
    }
    for (final BillNotice n in installmentNotices(plans, DateTime.now(), lang: lang)) {
      final tz.TZDateTime when = tz.TZDateTime(
        tz.local,
        n.when.year,
        n.when.month,
        n.when.day,
        n.when.hour,
      );
      try {
        await _plugin.zonedSchedule(
          id: n.id,
          title: n.title,
          body: n.body,
          scheduledDate: when,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'installments',
              'Installments',
              channelDescription: 'A payment before it is due.',
              importance: Importance.high,
              priority: Priority.high,
              icon: 'ic_stat_moneyday',
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      } catch (e) {
        lastError = 'installment schedule: $e';
      }
    }
  }

  /// 1234.5 -> "1,234.50", and 900 -> "900". One formatter for the whole app:
  /// a number reads the same in a notice as it does on the screen.
  static String money(double v) => formatMoney(v);

  /// One notice, now, on the same permission the reminders use. Called by the
  /// automation after it writes an entry; the batching happens before this, so
  /// a burst of messages is one call.
  static Future<void> postAuto(String title, String body) async {
    if (kIsWeb || !_ready || !granted) return;
    try {
      // With the app locked, the amount and the account stay off the lock
      // screen: the notice still arrives, but the figures are behind the
      // passcode, which is the whole point of having one.
      final bool locked = await _lockIsOn();
      await _plugin.show(
        id: 4400,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'automation',
            'Automation',
            channelDescription: 'A bank message was recorded in your ledger.',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
            icon: 'ic_stat_moneyday',
            visibility: locked
                ? NotificationVisibility.private
                : NotificationVisibility.public,
          ),
        ),
      );
    } catch (e) {
      lastError = 'auto notice: $e';
    }
  }

  /// Whether the app's own passcode is set. Read from the phone's own file, the
  /// same one the lock screen reads.
  static Future<bool> _lockIsOn() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String raw = prefs.getString(AppLock.kKey) ?? '';
      return raw.contains('"on":true');
    } catch (_) {
      return false;
    }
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
    tz.TZDateTime when = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
    );
    if (!when.isAfter(now)) when = when.add(const Duration(days: 1));
    return when;
  }
}
