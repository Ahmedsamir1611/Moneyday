/// Formats from other places: a European amount, a date in either order, an
/// impossible date, and an amount nobody pays.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/sms_parse.dart';

void main() {
  test('1.234,56 is one thousand two hundred and thirty four', () {
    final SmsReading r = parseSms(
      'TESTBANK',
      'Purchase of EUR 1.234,56 at SHOP with card 4368',
    );
    expect(r.amount, closeTo(1234.56, 0.001));
  });

  test('an ordinary amount is not read as European', () {
    final SmsReading r = parseSms('TESTBANK', 'Purchase of EGP 240.00 at SHOP');
    expect(r.amount, closeTo(240.00, 0.001));
  });

  test('a month-first date is read, not dropped', () {
    final SmsReading r = parseSms(
      'TESTBANK',
      'Purchase of EGP 60.00 at SHOP on 05/13/2026',
      now: DateTime(2026, 12, 17),
    );
    expect(r.when, isNotNull, reason: '13 is a day, 5 is a month');
    expect(r.when!.month, 5);
    expect(r.when!.day, 13);
  });

  test('an impossible date is not turned into a real one', () {
    final SmsReading r = parseSms(
      'TESTBANK',
      'Purchase of EGP 60.00 at SHOP on 31/02/2026',
      now: DateTime(2026, 12, 17),
    );
    expect(r.when, isNull, reason: 'the 31st of February does not exist');
  });

  test('an amount no one pays is refused rather than written', () {
    final SmsReading r = parseSms(
      'TESTBANK',
      'Purchase of EGP 999,999,999,999.00 at SHOP',
      now: DateTime(2026, 12, 17),
    );
    expect(r.amount, 0, reason: 'not read as a purchase');
    expect(r.ok, isFalse);
    expect(r.reason, 'no amount');
  });
}
