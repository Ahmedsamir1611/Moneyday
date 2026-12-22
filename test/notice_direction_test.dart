/// A debit is announced as money leaving.
///
/// His HSBC message: "PAYMOBS*AGORA Ven Purchase from 014-328***-001 EGP
/// 100.00- Your available balance is EGP 16,823.74" - the trailing minus is a
/// debit. The row was recorded correctly as spending, and the notice said
/// "100 EGP into HSBC", which reads as money arriving.

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/auto_notice.dart';
import 'package:moneyday/data/sms_parse.dart';

/// His own message, verbatim.
const String _paymob =
    'From HSBC: 22DEC26 PAYMOBS*AGORA Ven Purchase from 014-328***-001 EGP '
    '100.00- Your available balance is EGP 16,823.74';

void main() {
  test('the trailing minus is a debit', () {
    final SmsReading r = parseSms(
      'HSBC',
      _paymob,
      now: DateTime(2026, 12, 22, 14, 20),
    );
    expect(r.ok, isTrue);
    expect(r.outgoing, isTrue, reason: 'the minus at the end of the amount');
    expect(r.amount, 100);
    expect(r.isTransfer, isFalse, reason: 'a purchase, not a transfer');
  });

  test('the notice says where the money went, not where it came from', () {
    const Wrote spent = Wrote(
      merchant: '',
      amount: 100,
      currency: 'EGP',
      account: 'HSBC',
    );
    expect(
      AutoNotice.bodyFor(<Wrote>[spent], false),
      '100 EGP from HSBC',
      reason: 'a debit leaves the account',
    );
    const Wrote earned = Wrote(
      merchant: '',
      amount: 100,
      currency: 'EGP',
      account: 'HSBC',
      outgoing: false,
    );
    expect(
      AutoNotice.bodyFor(<Wrote>[earned], false),
      '100 EGP into HSBC',
      reason: 'a credit arrives in it',
    );
  });
}
