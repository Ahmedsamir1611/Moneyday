/// The entry point the foreground service runs when the app is not on screen.
///
/// A message that arrives while the app is closed is parked by the phone's
/// receiver, and this is what writes it. It runs the SAME store and the SAME
/// ingest the screens use: the rules about what may be written - the one-time
/// codes that are never kept, the senders he allowed, the messages the reader
/// could not finish - live in one place, and a second implementation here would
/// be a second set of rules.
///
/// It is deliberately small. It loads, it drains the queue, it stops the
/// service. Anything that grows here should be a store method instead.
library;

import 'package:flutter/widgets.dart';

import 'data/sms_inbox.dart';
import 'data/store.dart';

/// Runs in a headless engine started by [SmsService] (Kotlin).
@pragma('vm:entry-point')
Future<void> smsBackgroundMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final MoneyStore store = MoneyStore();
    await store.load();
    await store.drainSmsQueue(background: true);
  } finally {
    // The phone is waiting on this: it reads what the write decided and puts it
    // in the notification. Said even when the write failed, so the receiver
    // stops waiting and the message stays on disk for the next open.
    await SmsInbox.finished();
  }
}
