/// A card purchase names its shop after the processor's prefix.
///
/// His message: "From HSBC: 22DEC26 PAYMOBS*AGORA Ven Purchase from
/// 014-328***-001 EGP 100.00- Your available balance is EGP 16,823.74". The row
/// was right about the money and empty about the shop, so it was titled
/// "Other".

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/sms_parse.dart';

const String _paymob =
    'From HSBC: 22DEC26 PAYMOBS*AGORA Ven Purchase from 014-328***-001 EGP '
    '100.00- Your available balance is EGP 16,823.74';

void main() {
  test('the shop after the processor prefix is the merchant', () {
    final SmsReading r = parseSms(
      'HSBC',
      _paymob,
      now: DateTime(2026, 12, 22, 14, 18),
    );
    expect(r.ok, isTrue);
    expect(r.outgoing, isTrue);
    expect(r.amount, 100);
    expect(
      r.merchant,
      'AGORA',
      reason: 'the name follows PAYMOBS* and the description follows the name',
    );
  });

  test('the same shape from another processor reads the same way', () {
    final SmsReading r = parseSms(
      'CIB',
      'CIB: Purchase of EGP 250.00 at SPINNEYS on 14/12/2026.',
      now: DateTime(2026, 12, 14, 12),
    );
    expect(r.merchant, 'SPINNEYS');
  });
}
