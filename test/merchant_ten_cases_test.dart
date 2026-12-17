/// The ten messages أحمد ran through 0.1.44, seven of which came back with the
/// wrong merchant, plus the English cases that already passed.
///
/// The rule was the fault, not one phrase: a merchant marker now outranks an
/// account marker, every candidate is looked at, and a candidate that turns out
/// to be his own account, card or balance is cut away and the search carries on.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/sms_parse.dart';

SmsReading parse(String body) =>
    parseSms('BANKMISR', body, now: DateTime(2026, 12, 18, 20, 30));

void main() {
  // 1 and 2: the account phrase must not swallow the shop, in either language.
  test('1. حسابك المنتهي does not beat لدى طلبات', () {
    expect(
      parse(
        'بنك مصر: تم خصم مبلغ 250.00 ج.م من حسابك المنتهي 4417 لدى طلبات',
      ).merchant,
      'طلبات',
    );
  });

  test('2. the same shape with a Latin shop name', () {
    final SmsReading r = parse(
      'بنك مصر: تم خصم مبلغ 250.00 ج.م من حسابك المنتهي 4417 لدى CARREFOUR',
    );
    expect(r.merchant, 'CARREFOUR');
    expect(r.last4, '4417');
  });

  // 3: the English merchant ran into the card wording.
  test('3. at CARREFOUR ending 4417 is CARREFOUR', () {
    final SmsReading r = parse(
      'CIB: purchase of EGP 120.00 at CARREFOUR ending 4417',
    );
    expect(r.merchant, 'CARREFOUR');
    expect(r.last4, '4417');
  });

  // 4: his own balance is not a shop.
  test('4. من رصيدك names no merchant', () {
    expect(parse('تم خصم 250.00 ج.م من رصيدك').merchant, isEmpty);
  });

  // 5 and 6: a merchant marker after the account phrase.
  test('5. من حسابك عند اوبر is اوبر', () {
    expect(parse('تم خصم 250.00 ج.م من حسابك عند اوبر').merchant, 'اوبر');
  });

  test('6. من حسابك في كارفور is كارفور', () {
    expect(parse('تم خصم 250.00 ج.م من حسابك في كارفور').merchant, 'كارفور');
  });

  // 7: a wallet is his own money, and the number after it is not a shop.
  test('7. من محفظتك إلى رقم names no merchant', () {
    expect(
      parse('تم تحويل 100.00 ج.م من محفظتك إلى 0100000000').merchant,
      isEmpty,
    );
  });

  // 8 and 9: nothing but an account phrase stays nothing.
  test('8. من حسابك alone names no merchant', () {
    expect(parse('تم خصم 250.00 ج.م من حسابك').merchant, isEmpty);
  });

  test('9. من بطاقتك alone names no merchant', () {
    expect(parse('تم خصم 250.00 ج.م من بطاقتك').merchant, isEmpty);
  });

  // 10: the merchant first, then the account phrase.
  test('10. لدى طلبات من حسابك المنتهي is طلبات', () {
    final SmsReading r = parse(
      'تم خصم 250.00 ج.م لدى طلبات من حسابك المنتهي 4417',
    );
    expect(r.merchant, 'طلبات');
    expect(r.last4, '4417');
  });

  test('the English cases that already passed still pass', () {
    expect(
      parse(
        'Purchase of EGP 250.00 at CARREFOUR on 15/12/2026 with card ending 4417',
      ).merchant,
      'CARREFOUR',
    );
    expect(
      parse('You spent EGP 90.00 at UBER on your card ending 4368').merchant,
      'UBER',
    );
    expect(
      parse(
        'InstaPay: Transfer received: EGP 300.00 from Ahmed Samir on 15/12/2026.',
      ).merchant,
      'Ahmed Samir',
    );
  });

  test('the amount and the direction are untouched by any of this', () {
    final SmsReading r = parse(
      'بنك مصر: تم خصم مبلغ 250.00 ج.م من حسابك المنتهي 4417 لدى طلبات',
    );
    expect(r.amount, 250.0);
    expect(r.outgoing, isTrue);
    expect(r.last4, '4417');
    expect(r.ok, isTrue);
  });
}
