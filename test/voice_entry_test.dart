/// Speaking an entry fills what it is sure of and nothing else.
///
/// The recogniser itself needs a phone with a microphone, so what is tested
/// here is the part that decides: which figure it heard, which shop, and that
/// a sentence with no figure fills no amount at all.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/voice.dart';

void main() {
  test('an English sentence gives its amount and its shop', () {
    final VoiceFill f = readSpokenEntry('spent 250 pounds at Spinneys');
    expect(f.amount, 250);
    expect(f.merchant.toLowerCase(), contains('spinneys'));
    expect(f.heard, isNotEmpty);
  });

  test('an Arabic sentence gives its amount and its shop', () {
    final VoiceFill f = readSpokenEntry('صرفت ٧٥ جنيه من بقالة');
    expect(f.amount, isNotNull);
    expect(f.merchant, contains('بقالة'));
  });

  test('a sentence with no figure fills no amount', () {
    final VoiceFill f = readSpokenEntry('قهوة مع أحمد');
    expect(
      f.amount,
      isNull,
      reason: 'a wrong amount is worse than an empty field',
    );
    expect(f.merchant, isNotEmpty);
  });

  test('a figure written with a currency word is still read', () {
    expect(readSpokenEntry('paid 1,299.50 EGP at Carrefour').amount, 1299.5);
  });

  test('speaking fills empty fields and leaves typed ones alone', () {
    final VoiceFill f = readSpokenEntry('spent 250 at Spinneys');
    final VoiceEdit empty = voiceEditFor(f, amountText: '', merchantText: '');
    expect(empty.amount, '250');
    expect(empty.merchant!.toLowerCase(), contains('spinneys'));

    final VoiceEdit typed = voiceEditFor(
      f,
      amountText: '99',
      merchantText: 'My own words',
    );
    expect(typed.amount, isNull, reason: 'his figure stays');
    expect(typed.merchant, isNull, reason: 'his words stay');
  });

  test('nothing heard gives nothing', () {
    final VoiceFill f = readSpokenEntry('   ');
    expect(f.amount, isNull);
    expect(f.merchant, isEmpty);
  });
}
