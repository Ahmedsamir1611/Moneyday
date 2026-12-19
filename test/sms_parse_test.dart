/// Direction is settled from the shape of the sentence, not from a bank's
/// template. These are the shapes real messages use, and the one shape that is
/// genuinely ambiguous and must stay held.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/sms_parse.dart';

SmsReading read(String body, {String sender = 'CIB'}) =>
    parseSms(sender, body, now: DateTime(2026, 12, 15, 20));

void main() {
  test('a transfer to a named party is money out', () {
    final SmsReading r = read(
      'National Bank of Egypt: you transferred EGP 1,200.00 to VODAFONE on 15/12/2026',
      sender: 'NBE',
    );
    expect(r.ok, isTrue);
    expect(r.outgoing, isTrue);
    expect(r.amount, 1200);
  });

  test('a payment at a merchant is money out', () {
    final SmsReading r = read('Telda: EGP 75.50 at UBER', sender: 'Telda');
    expect(r.ok, isTrue);
    expect(r.outgoing, isTrue);
    expect(r.amount, 75.50);
  });

  test('a card purchase is money out', () {
    final SmsReading r = read(
      'CIB: Purchase of EGP 486.50 at CARREFOUR on card ending 4821.',
    );
    expect(r.ok, isTrue);
    expect(r.outgoing, isTrue);
  });

  test('money received from a named party is money in', () {
    final SmsReading r = read('You received EGP 500.00 from SALMA');
    expect(r.ok, isTrue);
    expect(r.outgoing, isFalse);
  });

  test('an Arabic transfer to a named party is money out', () {
    final SmsReading r = read(
      'تم تحويل مبلغ 240.00 ج.م إلى فودافون',
      sender: 'BDC',
    );
    expect(r.ok, isTrue);
    expect(r.outgoing, isTrue);
  });

  test('a sentence with an amount and no direction at all stays held', () {
    final SmsReading r = read(
      'BDC: transaction of EGP 240.00 ref 8891',
      sender: 'BDC',
    );
    expect(r.ok, isFalse);
    expect(r.reason, 'no direction');
  });

  test('a code is still dropped', () {
    final SmsReading r = read(
      'CIB: your verification code is 483920. Do not share it.',
    );
    expect(r.isOtp, isTrue);
    expect(r.ok, isFalse);
  });
}
