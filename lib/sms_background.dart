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

import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/sms_inbox.dart';
import 'data/store.dart';
import 'data/supabase.dart';

/// Runs in a headless engine started by [SmsService] (Kotlin).
@pragma('vm:entry-point')
Future<void> smsBackgroundMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    // The client the app starts in `main()` has to be started here too: this
    // entrypoint never runs `main`, so nothing initialised Supabase and every
    // write from this engine had no session to write with. The message was
    // taken off the phone's queue and then had nowhere to go.
    await startSupabase();
    final MoneyStore store = MoneyStore();
    await store.load();
    // The engine is what carries a row to the account, and it is built here
    // and nowhere else on this path: `main()` sets it for the screens, and this
    // entrypoint never runs `main()`. Without it the store loaded in account
    // mode with nothing to write to, so the row lived in memory, the queue was
    // emptied, and the process ended.
    store.engineFactory = buildEngine;
    // The rules live on the account, not on the phone: `_persist` writes no
    // local copy in database mode, so a store that only ran `load()` has no
    // banks, no linked senders and no automation settings at all. A message
    // read with no rules finds no account for itself, is held as "needs you",
    // and the row is written only when the app opens and pulls the profile -
    // which is exactly the sequence he photographed: "needs you" at once, the
    // row two minutes later on open, and "nothing read with the app closed yet"
    // because a read that only held messages returns before the counters.
    try {
      await store.pullProfile();
    } catch (e) {
      await _recordFailure(e);
    }
    await store.drainSmsQueue(background: true);
  } catch (e) {
    // The engine could not get as far as the write at all. That used to look
    // exactly like a successful write from the outside: no rows and no reason.
    // The failure is written where the page can read it.
    await _recordFailure(e);
  } finally {
    // The phone is waiting on this: it reads what the write decided and puts it
    // in the notification. Said even when the write failed, so the receiver
    // stops waiting and the message stays on disk for the next open.
    await SmsInbox.finished();
  }
}

/// Writes the failure where the automation page reads its facts.
///
/// The same record the store keeps, merged rather than replaced: a write that
/// failed must not wipe the counters that were already there.
Future<void> _recordFailure(Object e) async {
  const String key = 'money-tracker.smsReader.v1';
  try {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String raw = prefs.getString(key) ?? '';
    Map<String, dynamic> j = <String, dynamic>{};
    if (raw.isNotEmpty) {
      final dynamic decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) j = decoded;
    }
    j['wAt'] = DateTime.now().toIso8601String();
    j['wErr'] = '${e.runtimeType}: $e';
    j['wWrote'] = 0;
    await prefs.setString(key, jsonEncode(j));
    await SmsInbox.setOutcome('Not saved: the app could not start the writer');
  } catch (_) {
    // Nothing left to say it with.
  }
}
