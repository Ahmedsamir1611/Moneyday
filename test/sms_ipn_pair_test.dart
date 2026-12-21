/// The two messages one instant transfer between his own accounts produced,
/// verbatim. They parsed right in the import on his phone; these pin them so a
/// later change to the reader cannot quietly lose them.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/sms_parse.dart';

SmsReading read(String sender, String body) =>
    parseSms(sender, body, now: DateTime(2026, 12, 22, 1, 12));

void main() {
  const String credit =
      'Your HSBC Account ********5001 was credited with IPN inward transfer '
      'for EGP 1.00 on 22-12-2026 01:12 from AHMED MOHAMED SAMIR MORSI HASSAN '
      'with reference 0d873ea8.';
  const String debit =
      'IPN transfer sent with amount of EGP 1.00 from 1153 on 22/12 at 01:12 AM. '
      'Ref# 0d873ea8.';

  test('the credit reads as money in, one pound', () {
    final SmsReading r = read('HSBC', credit);
    expect(r.ok, isTrue);
    expect(r.amount, 1);
    expect(r.outgoing, isFalse);
    expect(r.currency, 'EGP');
    expect(r.when?.year, 2026);
    expect(r.when?.month, 12);
    expect(r.when?.day, 22);
  });

  test('the debit reads as money out, one pound', () {
    final SmsReading r = read('QNB', debit);
    expect(r.ok, isTrue);
    expect(r.amount, 1);
    expect(r.outgoing, isTrue);
    expect(r.currency, 'EGP');
  });

  test('both name the same transfer, so the pair can be told apart', () {
    // The reference is the only thing tying the two halves together: the
    // amounts match, the directions are opposite, and the accounts differ.
    final SmsReading a = read('HSBC', credit);
    final SmsReading b = read('QNB', debit);
    expect(a.amount, b.amount);
    expect(a.outgoing, isNot(b.outgoing));
    expect(credit.toLowerCase(), contains('0d873ea8'));
    expect(debit.toLowerCase(), contains('0d873ea8'));
  });
}
