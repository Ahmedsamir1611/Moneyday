/// Prints what the reader makes of a set of messages written in the shapes
/// banks actually use. Not a test suite: a table to look at, so a wrong reading
/// is visible rather than asserted.
///
///   dart run tool/parse_check.dart
import '../lib/data/sms_parse.dart';

void main() {
  final DateTime now = DateTime(2026, 12, 15, 21, 0);
  final List<List<String>> cases = <List<String>>[
    <String>['CIB', 'Dear Customer, a purchase of EGP 450.00 was made at Carrefour on 15/12/2026 with card ending 4821. Available balance EGP 3,120.55.'],
    <String>['NBE', 'Your account was debited EGP 1,200.00 at VODAFONE on 14-12-2026. Ref 887123.'],
    <String>['Banque Misr', 'تم خصم مبلغ 250.00 ج.م من حسابك لدى Talabat بتاريخ 15/12/2026.'],
    <String>['QNB', 'You have received a credit of EGP 12,500.00 from SALARY on 13/12/2026.'],
    <String>['ADCB', 'Payment of AED 89.00 at SPINNEYS using card ending 9033 on 12/12/2026.'],
    <String>['HSBC', 'A withdrawal of USD 200.00 was made at ATM on 11 Dec 2026, card ****4410.'],
    <String>['Telda', 'You paid EGP 75.50 to Uber on 15/12/2026.'],
    <String>['AAIB', 'تم إيداع مبلغ 5,000.00 ج.م في حسابك بتاريخ 10/12/2026.'],
    <String>['InstaPay', 'Transfer received: EGP 300.00 from Ahmed Samir on 15/12/2026.'],
    <String>['CIB', 'Your verification code is 483920. Do not share it with anyone.'],
    <String>['NBE', 'كود التحقق الخاص بك هو 771204 لا تشارك الرمز مع أي شخص.'],
    <String>['+201000000000', 'Your OTP for login is 5521'],
    <String>['Vodafone', 'Your bundle is renewed.'],
    <String>['CIB', 'EGP 60.00 spent on your card ending 4821.'],
    <String>['NBE', 'Dear customer your balance is EGP 4,300.00 as of 15/12/2026.'],
  ];

  for (final List<String> c in cases) {
    final SmsReading r = parseSms(c[0], c[1], now: now);
    final String verdict = r.isOtp
        ? 'CODE  (dropped)'
        : r.ok
            ? '${r.outgoing ? 'OUT' : 'IN '} ${r.amount} ${r.currency} | ${r.bankName} | ${r.merchant} | ${r.last4} | ${r.when?.toIso8601String().substring(0, 10)}'
            : 'HELD  (${r.reason})';
    print('${c[0].padRight(12)} ${verdict.padRight(64)} ${r.ok ? r.dedupeKey : ''}');
  }
}
