import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/reminders.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';

/// The one time the app asks for notifications on its own.
///
/// The reminder code asks from the places that set a reminder - saving a bill,
/// or the Settings row - which leaves the every-four-hours nudge unasked for
/// anyone who never makes a bill. This is that gap closed: one card at first
/// launch, just after the tour, then never again whatever he answers.
class ReminderAsk {
  ReminderAsk._();

  static const String kSeenKey = 'money-tracker.reminderAsk.v1';

  /// Whether this install has already been asked. A stored value of the wrong
  /// type is treated as "not asked yet", the same way the launch reads its own
  /// flags: a damaged pref is not worth a crash.
  static Future<bool> seen() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      return prefs.getBool(kSeenKey) ?? false;
    } catch (_) {
      return true; // cannot tell, so do not nag
    }
  }

  static Future<void> markSeen() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool(kSeenKey, true);
    } catch (_) {
      // Losing the flag asks once more next launch. Not worth failing over.
    }
  }

  /// The whole decision, in one place so it can be tested without a phone:
  /// ask only if he has not been asked and the phone has not already allowed
  /// notifications.
  static bool shouldAsk({required bool asked, required bool granted}) =>
      !asked && !granted;
}

/// The card itself: what it is for, the one button that asks the phone, and a
/// way out. Both answers close it for good.
Future<void> showReminderAsk(
  BuildContext context, {
  required Palette p,
  required MoneyStrings t,
}) async {
  await Reminders.refresh();
  if (!ReminderAsk.shouldAsk(
    asked: await ReminderAsk.seen(),
    granted: Reminders.granted,
  ))
    return;
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    useSafeArea: true,
    context: context,
    isScrollControlled: true,
    // A sheet is a sheet on a desk too: it keeps a reading width and
    // sits in the middle of the window instead of running edge to edge.
    constraints: const BoxConstraints(maxWidth: 560),
    backgroundColor: Colors.transparent,
    builder: (BuildContext ctx) => Directionality(
      textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
      child: Container(
        padding: const EdgeInsets.fromLTRB(Space.page, 18, Space.page, 20),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          border: Border.all(color: p.ring),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                  Icons.notifications_active_rounded,
                  size: 19,
                  color: kAccent,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    t.remindAskTitle,
                    style: MoneyText.base(
                      p,
                      size: 17,
                      w: FontWeight.w700,
                      height: 1.2,
                      tracking: -0.01,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              t.remindAskBody,
              style: MoneyText.base(
                p,
                size: 12.5,
                color: p.ink3,
                height: 1.45,
                tracking: 0,
              ),
            ),
            const SizedBox(height: 16),
            GestureDetector(
              onTap: () async {
                await ReminderAsk.markSeen();
                if (!ctx.mounted) return;
                Navigator.of(ctx).pop();
                await Reminders.ask(lang: t.ar ? 'ar' : 'en');
              },
              behavior: HitTestBehavior.opaque,
              child: Container(
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: kAccent,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  t.remindAllow,
                  style: MoneyText.base(
                    p,
                    size: 13.5,
                    w: FontWeight.w700,
                    color: Colors.white,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: () async {
                await ReminderAsk.markSeen();
                if (!ctx.mounted) return;
                Navigator.of(ctx).pop();
              },
              behavior: HitTestBehavior.opaque,
              child: Container(
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.ring),
                ),
                child: Text(
                  t.remindNotNow,
                  style: MoneyText.base(
                    p,
                    size: 12.5,
                    w: FontWeight.w600,
                    color: p.ink2,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
