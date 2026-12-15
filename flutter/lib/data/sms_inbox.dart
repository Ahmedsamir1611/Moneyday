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

/// The phone side, spoken to over a channel the Android activity answers.
/// On web and on a device that has not granted the permission, every call
/// returns empty and [granted] stays false, so the page can say so plainly.
class SmsInbox {
  SmsInbox._();

  static const MethodChannel _channel = MethodChannel('moneyday/sms');

  static bool granted = false;
  static DateTime? lastCheck;
  static int readCount = 0;
  static String lastError = '';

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
    if (kIsWeb || !granted) return const <SmsMessage>[];
    try {
      final List<dynamic> raw = (await _channel.invokeMethod<List<dynamic>>('read', <String, dynamic>{
        'senders': senders,
        'since': since?.millisecondsSinceEpoch ?? 0,
        'limit': limit,
      })) ??
          <dynamic>[];
      final List<SmsMessage> out = <SmsMessage>[];
      for (final dynamic row in raw) {
        if (row is! Map) continue;
        final String body = (row['body'] as String?) ?? '';
        final String address = (row['address'] as String?) ?? '';
        final int ms = (row['date'] as int?) ?? 0;
        final bool otp = isOtpOnly(body);
        if (otp) continue; // dropped here, before anything can store or show it
        out.add(SmsMessage(
          address: address,
          body: body,
          date: DateTime.fromMillisecondsSinceEpoch(ms),
          isOtpOnly: false,
          amount: parseAmount(body),
        ));
      }
      lastCheck = DateTime.now();
      readCount = out.length;
      lastError = '';
      return out;
    } catch (e) {
      lastError = 'read: $e';
      lastCheck = DateTime.now();
      return const <SmsMessage>[];
    }
  }

  /// A code with no money in it. Both signals are needed: a payment message can
  /// mention a reference number, and a code message never carries an amount.
  static bool isOtpOnly(String body) {
    final String b = body.toLowerCase();
    final bool hasCode = RegExp(r'(?<!\d)\d{4,8}(?!\d)').hasMatch(body);
    final bool otpWord = RegExp(r'otp|one[-\s]?time|verification|passcode|كود|رمز|التحقق|مرة واحدة', caseSensitive: false).hasMatch(b);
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
