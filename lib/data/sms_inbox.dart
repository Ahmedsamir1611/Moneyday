import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

/// One message the phone handed us, with the two things this app decides about
/// it: whether it is only a one-time code, and what it looks like as a payment.
class SmsMessage {
  const SmsMessage({
    required this.address,
    required this.body,
    required this.date,
    required this.isOtpOnly,
    this.amount,
  });
  final String address;
  final String body;
  final DateTime date;

  /// A message that carries a code and no money. It is dropped before anything
  /// else happens to it: never queued, never stored, never shown.
  final bool isOtpOnly;
  final double? amount;

  bool get readable => amount != null && !isOtpOnly;
}

/// One sender the phone actually holds messages from, and how many.
class SmsSenderCount {
  const SmsSenderCount(this.address, this.count, {this.money = 0});
  final String address;
  final int count;

  /// How many of those messages actually carried a money figure. A sender with
  /// none is not a bank that wrote to him; it is a shop, a courier or a
  /// marketing list that happens to have his number.
  final int money;

  /// A sender worth offering first: it has written at least one message with an
  /// amount in it.
  bool get looksLikeMoney => money > 0;
}

/// The phone side, spoken to over a channel the Android activity answers.
/// On web and on a device that has not granted the permission, every call
/// returns empty and [granted] stays false, so the page can say so plainly.
/// What the last read actually did. The page used to infer this from a count
/// and a flag, and so printed a cause it had never been told.
enum SmsRead { none, ok, noPermission, error }

class SmsInbox {
  SmsInbox._();

  static const MethodChannel _channel = MethodChannel('moneyday/sms');

  static bool granted = false;

  /// Whether the phone will hand the app a message as it arrives.
  ///
  /// A different permission from [granted]: READ_SMS walks the inbox, and the
  /// delivery of a new message needs the receive one. The page says which of
  /// the two it holds, because "permission granted" over a reader that is never
  /// handed anything is the sentence that hid this for a week.
  static bool canReceive = false;

  /// When the phone last handed this app a message, and how many it has ever
  /// handed over. Zero count means the broadcast has never arrived, which is a
  /// different fault from one that arrives and cannot be written.
  static DateTime? receiverAt;
  static int receiverCount = 0;
  static DateTime? lastCheck;
  static int readCount = 0;

  /// What the last scan actually saw, so a scan that found nothing can say why
  /// instead of leaving him with a zero.
  static int scannedCount = 0;
  static int otpDropped = 0;

  /// Of the messages kept, how many carry a money figure and how many do not.
  static int withAmountCount = 0;

  /// Rows the phone walked but did not hand over, so the counts add up.
  static int unreturnedCount = 0;
  static int noAmountCount = 0;
  static int skippedSender = 0;
  static bool channelAnswered = false;
  static String lastError = '';
  static SmsRead lastOutcome = SmsRead.none;

  /// The system page for this app, for the case where the permission will not
  /// be granted from inside the app any more and he has to do it himself.
  static Future<bool> openSystemSettings() async {
    if (kIsWeb) return false;
    try {
      return (await _channel.invokeMethod<bool>('openSettings')) ?? false;
    } catch (e) {
      lastError = 'settings: $e';
      return false;
    }
  }

  static Future<void> refreshPermission() async {
    if (kIsWeb) return;
    try {
      granted = (await _channel.invokeMethod<bool>('permission')) ?? false;
    } catch (e) {
      lastError = 'permission: $e';
      granted = false;
    }
  }

  static Future<bool> ask() async {
    if (kIsWeb) return false;
    try {
      granted = (await _channel.invokeMethod<bool>('request')) ?? false;
    } catch (e) {
      lastError = 'request: $e';
    }
    return granted;
  }

  /// Reads messages from [senders] since [since] and returns them with the OTP
  /// rule already applied, so no caller can accidentally show one.
  static Future<List<SmsMessage>> readNow({
    List<String> senders = const <String>[],
    DateTime? since,
    int limit = 200,
  }) async {
    if (kIsWeb || !granted) {
      lastOutcome = SmsRead.noPermission;
      return const <SmsMessage>[];
    }
    try {
      final dynamic answer = await _channel.invokeMethod<dynamic>(
        'read',
        <String, dynamic>{
          'senders': senders,
          'since': since?.millisecondsSinceEpoch ?? 0,
          'limit': limit,
        },
      );
      List<dynamic> raw = <dynamic>[];
      int scanned = 0;
      skippedSender = 0;
      if (answer is Map) {
        raw = (answer['messages'] as List<dynamic>?) ?? <dynamic>[];
        scanned = (answer['scanned'] as int?) ?? raw.length;
        skippedSender = (answer['skippedSender'] as int?) ?? 0;
        channelAnswered = (answer['permission'] as bool?) ?? true;
        final String why = (answer['error'] as String?) ?? '';
        if (why.isNotEmpty) lastError = why;
      } else if (answer is List) {
        // An older device side answered with the rows alone.
        raw = answer;
        scanned = answer.length;
        channelAnswered = true;
      }
      otpDropped = 0;
      noAmountCount = 0;
      withAmountCount = 0;
      final List<SmsMessage> out = <SmsMessage>[];
      for (final dynamic row in raw) {
        if (row is! Map) continue;
        final String body = (row['body'] as String?) ?? '';
        final String address = (row['address'] as String?) ?? '';
        final int ms = (row['date'] as int?) ?? 0;
        final bool otp = isOtpOnly(body);
        if (otp) {
          otpDropped++;
          continue; // dropped here, before anything can store or show it
        }
        out.add(
          SmsMessage(
            address: address,
            body: body,
            date: DateTime.fromMillisecondsSinceEpoch(ms),
            isOtpOnly: false,
            amount: parseAmount(body),
          ),
        );
      }
      lastCheck = DateTime.now();
      readCount = out.length;
      scannedCount = scanned;
      noAmountCount = out.where((SmsMessage m) => m.amount == null).length;
      withAmountCount = out.length - noAmountCount;
      // What the phone walked and never handed over - the limit, or rows it
      // could not read. Counted so the line on the page adds up: walked =
      // codes + kept + this. It used to be invisible, and the four numbers on
      // the screen described three different sets.
      unreturnedCount = (scanned - (raw.length + skippedSender)).clamp(
        0,
        scanned,
      );
      // The phone's own verdict, kept as a verdict: refused, failed, or read.
      if (!channelAnswered) {
        lastOutcome = SmsRead.noPermission;
        if (lastError.isEmpty) lastError = 'the phone refused the read';
      } else if (lastError.isNotEmpty) {
        lastOutcome = SmsRead.error;
      } else {
        lastOutcome = SmsRead.ok;
        lastError = '';
      }
      return out;
    } catch (e) {
      lastError = '$e';
      lastOutcome = SmsRead.error;
      lastCheck = DateTime.now();
      return const <SmsMessage>[];
    }
  }

  /// Who has actually written to this phone, and how many messages each one
  /// left. Nothing is stored and nothing is written: this is the list he picks
  /// his banks from, so it comes from the messages themselves rather than from
  /// the accounts the app already knows.
  // ---------------------------------------------------- the background reader --

  /// Messages the phone parked while the app was closed, as the phone stored
  /// them. Taking the queue empties it, so a message is written once.
  /// What the phone is holding, without taking it.
  ///
  /// The queue used to be emptied as it was read, so a write that failed after
  /// that point lost the message: the phone showed "handed over 2 messages" and
  /// the ledger showed nothing, because the two were taken and then dropped.
  static Future<List<SmsMessage>> peekQueue() async {
    if (kIsWeb) return const <SmsMessage>[];
    try {
      final dynamic raw = await _channel.invokeMethod<dynamic>('peekQueue');
      return _parseQueue(raw);
    } catch (_) {
      return const <SmsMessage>[];
    }
  }

  /// Drops what was waiting, called once it has been written.
  static Future<void> clearQueue() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<bool>('clearQueue');
    } catch (_) {}
  }

  static List<SmsMessage> _parseQueue(dynamic raw) {
    if (raw is! String || raw.isEmpty || raw == '[]') return const <SmsMessage>[];
    final dynamic decoded = jsonDecode(raw);
    if (decoded is! List) return const <SmsMessage>[];
    return <SmsMessage>[
      for (final dynamic item in decoded)
        if (item is Map)
          SmsMessage(
            address: '${item['address'] ?? ''}',
            body: '${item['body'] ?? ''}',
            date: DateTime.fromMillisecondsSinceEpoch(
              (item['date'] as num?)?.toInt() ?? 0,
            ),
            isOtpOnly: false,
          ),
    ];
  }

  static Future<List<SmsMessage>> takeQueue() async {
    if (kIsWeb) return const <SmsMessage>[];
    try {
      final dynamic raw = await _channel.invokeMethod<dynamic>('takeQueue');
      if (raw is! String || raw.isEmpty || raw == '[]')
        return const <SmsMessage>[];
      final dynamic decoded = jsonDecode(raw);
      if (decoded is! List) return const <SmsMessage>[];
      return <SmsMessage>[
        for (final dynamic item in decoded)
          if (item is Map)
            SmsMessage(
              address: '${item['address'] ?? ''}',
              body: '${item['body'] ?? ''}',
              date: DateTime.fromMillisecondsSinceEpoch(
                (item['date'] as num?)?.toInt() ?? 0,
              ),
              isOtpOnly: false,
            ),
      ];
    } catch (_) {
      return const <SmsMessage>[];
    }
  }

  /// How many messages are waiting on the phone. Used by the page to say that
  /// something is waiting rather than that nothing arrived.
  /// One line for the phone's own notification: what the last read decided.
  static Future<void> setOutcome(String line) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<bool>('setOutcome', <String, dynamic>{
        'text': line,
      });
    } catch (_) {}
  }

  /// Tells the phone the background write has finished.
  ///
  /// The receiver starts a headless engine and used to read the outcome the
  /// moment the entrypoint was scheduled, so it read an empty file and ended
  /// the broadcast while the write was still running. It waits on this now.
  static Future<void> finished() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<bool>('serviceFinished');
    } catch (_) {}
  }

  static Future<int> queueSize() async {
    if (kIsWeb) return 0;
    try {
      return (await _channel.invokeMethod<int>('queueSize')) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// Whether the phone will leave the reader alone, and whether it can still be
  /// asked. Read on every device: the answer is the phone's.
  static bool batteryExempt = false;
  static bool batteryCanAsk = false;

  /// The phone's maker, lower-cased, and whether it ships a battery screen of
  /// its own. Both come from the phone on every check, never from a table in
  /// the app: a table is a guess about a device we have not seen.
  static String batteryManufacturer = '';
  static bool vendorSettingsAvailable = false;

  /// Whether the reader's own notification can be shown (Android 13+). Without
  /// it the reader still runs; he simply cannot see it running.
  static bool notificationsAllowed = true;

  /// Which screen the last request opened: dialog, list, vendor, app or none.
  /// The page says where it took him instead of assuming it worked.
  static String lastBatteryRoute = '';


  static Future<void> refreshBatteryState() async {
    if (kIsWeb) return;
    try {
      final dynamic raw = await _channel.invokeMethod<dynamic>('batteryState');
      if (raw is Map) {
        batteryExempt = raw['exempt'] == true;
        batteryCanAsk = raw['canAsk'] == true;
        batteryManufacturer = '${raw['manufacturer'] ?? ''}';
        vendorSettingsAvailable = raw['vendor'] == true;
        notificationsAllowed = raw['notifications'] != false;
        // The same answer the phone gives for READ_SMS, so the page's idea of
        // the permission is never older than the moment it drew itself.
        if (raw['permission'] is bool) granted = raw['permission'] as bool;
        if (raw['receive'] is bool) canReceive = raw['receive'] as bool;
        final int at = (raw['receiverAt'] as num?)?.toInt() ?? 0;
        receiverAt = at > 0
            ? DateTime.fromMillisecondsSinceEpoch(at)
            : null;
        receiverCount = (raw['receiverCount'] as num?)?.toInt() ?? 0;
      }
    } catch (_) {
      batteryExempt = false;
      batteryCanAsk = false;
    }
  }

  static Future<void> requestBatteryExemption() async {
    if (kIsWeb) return;
    try {
      final dynamic route =
          await _channel.invokeMethod<dynamic>('requestBatteryExemption');
      lastBatteryRoute = '${route ?? ''}';
    } catch (_) {
      lastBatteryRoute = '';
      // The page keeps saying reading is limited, which is the truth either way.
    }
  }

  /// The maker's own autostart screen, when the system's list does not hold
  /// this app at all.
  static Future<bool> openVendorSettings() async {
    if (kIsWeb) return false;
    try {
      return (await _channel.invokeMethod<bool>('openVendorSettings')) == true;
    } catch (_) {
      return false;
    }
  }

  static Future<List<SmsSenderCount>> scanSenders({
    int limit = 500,
    DateTime? since,
  }) async {
    if (kIsWeb || !granted) return const <SmsSenderCount>[];
    try {
      // The range is part of the question, not decoration: the list he picks
      // from has to be the senders who wrote inside the range he chose, or
      // every choice of range shows him the same counts.
      final dynamic answer = await _channel.invokeMethod<dynamic>(
        'read',
        <String, dynamic>{
          'senders': <String>[],
          'since': since?.millisecondsSinceEpoch ?? 0,
          'limit': limit,
        },
      );
      List<dynamic> raw = <dynamic>[];
      if (answer is Map) {
        raw = (answer['messages'] as List<dynamic>?) ?? <dynamic>[];
      } else if (answer is List) {
        raw = answer;
      }
      final Map<String, int> counts = <String, int>{};
      final Map<String, int> money = <String, int>{};
      final List<String> order = <String>[];
      for (final dynamic row in raw) {
        if (row is! Map) continue;
        final String address = (row['address'] as String?) ?? '';
        if (address.trim().isEmpty) continue;
        if (!counts.containsKey(address)) order.add(address);
        counts[address] = (counts[address] ?? 0) + 1;
        // What makes a sender a bank rather than a shop: at least one message
        // with an amount in it. Counted here, where the bodies are already in
        // hand, instead of promoting everything that merely sent a text.
        final String body = (row['body'] as String?) ?? '';
        if (body.isNotEmpty && parseAmount(body) != null) {
          money[address] = (money[address] ?? 0) + 1;
        }
      }
      return <SmsSenderCount>[
        for (final String a in order)
          SmsSenderCount(a, counts[a] ?? 0, money: money[a] ?? 0),
      ];
    } catch (e) {
      lastError = 'scan: $e';
      return const <SmsSenderCount>[];
    }
  }

  /// A code with no money in it. Both signals are needed: a payment message can
  /// mention a reference number, and a code message never carries an amount.
  static bool isOtpOnly(String body) {
    final String b = body.toLowerCase();
    final bool hasCode = RegExp(r'(?<!\d)\d{4,8}(?!\d)').hasMatch(body);
    final bool otpWord = RegExp(
      r'otp|one[-\s]?time|verification|passcode|كود|رمز|التحقق|مرة واحدة',
      caseSensitive: false,
    ).hasMatch(b);
    final bool hasAmount = parseAmount(body) != null;
    return hasCode && otpWord && !hasAmount;
  }

  /// The first money figure in the message, or null when there is none. Handles
  /// the shapes Egyptian bank messages use: "EGP 1,299.00", "1,299.00 EGP",
  /// "مبلغ 240.00 ج.م".
  static double? parseAmount(String body) {
    final RegExp money = RegExp(
      r'(\d[\d,]*(?:\.\d{1,2})?)\s*(?:egp|ج\.?\s?م|جنيه|usd|eur|\$)'
      r'|(?:egp|usd|eur|\$)\s*(\d[\d,]*(?:\.\d{1,2})?)',
      caseSensitive: false,
    );
    final RegExpMatch? m = money.firstMatch(body);
    if (m == null) return null;
    final String digits = (m.group(1) ?? m.group(2) ?? '').replaceAll(',', '');
    return double.tryParse(digits);
  }
}
