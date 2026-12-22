/// Which bank a message belongs to.
///
/// The tester's screen: QNB's own sender id `qnbegypt` was read as the
/// National Bank of Egypt, because "nbe" sits inside q-nbe-gypt. Every message
/// from that sender was then labelled with a bank he does not have.
///
/// His rule, in his words: read the whole name, do not take words from inside
/// it. So: the sender id decides before the text; a name matches whole, as the
/// message wrote it ("Bank alahli", "QNB Egypt"); no word is cut out of a
/// longer run to find one; and when nothing is confirmed there is no bank.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/sms_parse.dart';

SmsReading _read(String sender, String body) =>
    parseSms(sender, body, now: DateTime(2026, 12, 20, 10, 30));

void main() {
  test('qnbegypt is QNB, never the National Bank of Egypt', () {
    final SmsReading r = _read(
      'qnbegypt',
      'Purchase of EGP 70.00 at METRO with card 5332',
    );
    expect(r.bankName, 'QNB Alahli');
    expect(r.bankName, isNot(contains('National')));
  });

  test('Bank alahli is the National Bank of Egypt', () {
    final SmsReading r = _read(
      'Bank alahli',
      'Purchase of EGP 120.00 at CARREFOUR with card 1234',
    );
    expect(r.bankName, 'National Bank of Egypt');
  });

  test('Bank alahli in the message text is the National Bank of Egypt', () {
    final SmsReading r = _read(
      '+201001234567',
      'Bank alahli: purchase of EGP 30.00 at LULU with card 1234',
    );
    expect(r.bankName, 'National Bank of Egypt');
  });

  test('QNB Egypt is QNB', () {
    final SmsReading r = _read(
      'QNB Egypt',
      'Purchase of EGP 55.00 at SHELL with card 5332',
    );
    expect(r.bankName, 'QNB Alahli');
  });

  test('CIB is CIB', () {
    final SmsReading r = _read('CIB', 'Purchase of EGP 40.00 at SPINNEYS');
    expect(r.bankName, 'CIB');
  });

  test('a code inside a longer run is never a match', () {
    // "alexnbe" is nobody's id: nothing is confirmed, so there is no bank.
    final SmsReading r = _read('alexnbe', 'Purchase of EGP 5.00 at SHOP');
    expect(r.bankName, '');
  });

  test('a name inside a longer word is never a match', () {
    // "notnbe" is one word, not the code NBE.
    final SmsReading r = _read('+201001234567', 'Paid EGP 9.00 at notnbe');
    expect(r.bankName, '');
  });

  test('the other short codes are read from the start of the id', () {
    expect(_read('cibegypt', 'x EGP 10 at A').bankName, 'CIB');
    expect(_read('hsbc', 'x EGP 10 at A').bankName, 'HSBC');
    expect(_read('telda', 'x EGP 10 at A').bankName, 'Telda');
  });

  test('the text never overrules the sender', () {
    // A QNB message that names another bank in its own words - an ATM, a
    // transfer - is still a QNB message.
    final SmsReading r = _read(
      'qnbegypt',
      'Purchase of EGP 300.00 at National Bank of Egypt ATM with card 5332',
    );
    expect(r.bankName, 'QNB Alahli');
  });

  test('an unknown sender with no name in the text has no bank', () {
    final SmsReading r = _read('+201001234567', 'Purchase of EGP 12.00 at X');
    expect(r.bankName, '');
    expect(r.ok, isTrue);
  });
}
