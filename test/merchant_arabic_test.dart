/// Defect 5, still open after the first pass: the Arabic merchant marker took
/// the account phrase instead of the shop.
///
/// "بنك مصر: تم خصم مبلغ 250.00 ج.م من حسابك المنتهي 4417 لدى طلبات" came back
/// with the merchant "حسابك المنتهي", so the row had no shop, no category and
/// no name he recognised. A merchant marker (لدى, عند) now beats the account
/// marker (من, في), and anything that reads as an account or a card is dropped
/// rather than taken as a merchant.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/sms_parse.dart';

SmsReading parse(String body) =>
    parseSms('BANKMISR', body, now: DateTime(2026, 12, 18, 20, 30));

void main() {
  test('the account phrase does not swallow the merchant', () {
    final SmsReading r = parse(
      'بنك مصر: تم خصم مبلغ 250.00 ج.م من حسابك المنتهي 4417 لدى طلبات',
    );
    expect(r.merchant, 'طلبات');
    expect(r.amount, 250.0);
    expect(r.outgoing, isTrue, reason: 'a deduction is money out');
    expect(r.last4, '4417');
  });

  test('a card phrase does not swallow the merchant either', () {
    final SmsReading r = parse(
      'بنك مصر: تم خصم مبلغ 180.00 ج.م من كارت 4368 لدى طلبات',
    );
    expect(r.merchant, 'طلبات');
    expect(r.last4, '4368');
  });

  test('a merchant named before the account phrase is still the merchant', () {
    final SmsReading r = parse(
      'بنك مصر: تم خصم مبلغ 90.00 ج.م لدى طلبات من كارت 4368',
    );
    expect(r.merchant, 'طلبات');
    expect(r.last4, '4368');
  });

  test('في still names a merchant when it is not his account', () {
    final SmsReading r = parse('تم خصم 120.00 ج.م في كارفور');
    expect(r.merchant, 'كارفور');
  });

  test('a message with no merchant keeps no merchant', () {
    final SmsReading r = parse(
      'بنك مصر: تم خصم مبلغ 250.00 ج.م من حسابك المنتهي 4417',
    );
    expect(r.merchant, isEmpty);
    expect(r.last4, '4417');
  });

  test('the English cases are untouched', () {
    final SmsReading a = parse(
      'Purchase of EGP 250.00 at CARREFOUR on 15/12/2026 with card ending 4417',
    );
    expect(a.merchant, 'CARREFOUR');
    final SmsReading b = parse(
      'You spent EGP 90.00 at UBER on your card ending 4368',
    );
    expect(b.merchant, 'UBER');
  });

  test('his own balance is not a merchant', () {
    // The tester's next two guesses: the account phrase is not the only one
    // that names his own money.
    final SmsReading a = parse('بنك مصر: تم خصم مبلغ 250.00 ج.م من رصيدك');
    expect(a.merchant, isEmpty);
    final SmsReading b = parse('بنك مصر: تم خصم مبلغ 250.00 ج.م من بطاقتك');
    expect(b.merchant, isEmpty);
    final SmsReading c = parse(
      'بنك مصر: تم خصم مبلغ 250.00 ج.م من رصيدك لدى طلبات',
    );
    expect(c.merchant, 'طلبات', reason: 'the shop after it is still the shop');
  });
}
