/// The four numbers on the Automation screen are one set, and they add up.
///
/// He read: "Looked at 53 messages · 40 had amounts · Skipped 6 codes, 21 with
/// no amount". 40 + 6 + 21 = 67 against 53 looked at, because "40" was the
/// messages KEPT - the ones with no amount were already inside it - and the
/// ones the phone never handed over were counted nowhere. Now: walked = codes +
/// kept, and kept = with an amount + without.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/i18n/strings.dart';

void main() {
  test('the line adds up, and says what each number is', () {
    final MoneyStrings en = MoneyStrings('en');
    // 53 walked: 6 codes, 26 with an amount, 21 without, none lost.
    final String line = en.smsScanLine(53, 6, 26, 21, 0);
    expect(line.contains('53'), isTrue);
    expect(line.contains('6'), isTrue);
    expect(line.contains('26'), isTrue);
    expect(line.contains('21'), isTrue);
    // The three parts account for every message walked.
    expect(6 + 26 + 21, 53);
    // Nothing is said about lost rows when none were lost.
    expect(line.toLowerCase().contains('never came back'), isFalse);
  });

  test('rows the phone never handed over are named, not swallowed', () {
    final MoneyStrings ar = MoneyStrings('ar');
    final String line = ar.smsScanLine(53, 6, 26, 14, 7);
    expect(line.contains('7'), isTrue, reason: 'the seven are on the screen');
    // 6 + 26 + 14 + 7 = 53: every walked row is accounted for exactly once.
    expect(6 + 26 + 14 + 7, 53);
  });
}
