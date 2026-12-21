/// The message that found the reader broken, read exactly as his bank writes
/// it. It carries two money figures, a masked account and a date with no
/// spaces, and every one of those was a way to log the wrong number.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/sms_parse.dart';

SmsReading read(String body, {String sender = 'HSBC'}) =>
    parseSms(sender, body, now: DateTime(2026, 12, 22, 0, 40));

void main() {
  // His message, verbatim.
  const String salary =
      'From HSBC: 22DEC26 Salary to 014-328***-001 EGP 23,923.00+ '
      'Your available balance is EGP 23,924.24';

  test('a salary credit is the transaction, not the balance', () {
    final SmsReading r = read(salary);
    expect(r.ok, isTrue);
    expect(
      r.amount,
      23923,
      reason: 'the balance 23,924.24 is not the money that moved',
    );
    expect(
      r.outgoing,
      isFalse,
      reason: 'the trailing plus says the money came in',
    );
    expect(r.currency, 'EGP');
  });

  test('the account digits are never read as the amount', () {
    final SmsReading r = read(salary);
    expect(
      r.amount,
      isNot(1),
      reason: 'the "001" on the end of 014-328***-001 is not a pound',
    );
    expect(r.last4, '001', reason: 'the masked account is the only key there');
  });

  test('the date is read from the message, and the time from its arrival', () {
    final SmsReading r = read(salary);
    expect(r.when, isNotNull);
    expect(r.when!.year, 2026);
    expect(r.when!.month, 12);
    expect(r.when!.day, 22);
  });

  test('"Salary to <account>" is a description, not a transfer', () {
    final SmsReading r = read(salary);
    expect(r.merchant.toLowerCase(), 'salary');
    expect(
      r.isTransfer,
      isFalse,
      reason: 'the "to" points at his own account, not at another person',
    );
  });

  test('a debit is read from its trailing minus', () {
    final SmsReading r = read(
      'From HSBC: 22DEC26 Purchase at CARREFOUR EGP 486.50- '
      'Your available balance is EGP 22,000.00',
    );
    expect(r.ok, isTrue);
    expect(r.amount, 486.50);
    expect(r.outgoing, isTrue);
  });

  test('a message with no balance line still reads', () {
    final SmsReading r = read(
      'From HSBC: 22DEC26 ATM withdrawal EGP 2,000.00-',
    );
    expect(r.ok, isTrue);
    expect(r.amount, 2000);
    expect(r.outgoing, isTrue);
  });

  test('a balance on its own never becomes an entry', () {
    final SmsReading r = read(
      'From HSBC: Your available balance is EGP 23,924.24',
    );
    expect(
      r.ok,
      isFalse,
      reason: 'a balance is not a transaction and must not be written',
    );
  });
}
