/// The Pay bill sheet has to say what its numbers mean.
///
/// The tester: AMOUNT read "500" with no unit while the card behind it read
/// "500 EGP", and DATE read "2026-12-18" where the rest of the app writes
/// "18 Dec 2026".
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/screens/bills_screen.dart';

void main() {
  test('a date is shown the way the rest of the app writes one', () {
    expect(prettyDate('2026-12-18'), '18 Dec 2026');
    expect(prettyDate('2027-02-01'), '1 Feb 2027');
    expect(prettyDate('nonsense'), 'nonsense');
  });

  test('a typed date is read in either form', () {
    expect(parseDateInput('2026-12-18'), '2026-12-18');
    expect(parseDateInput('18 Dec 2026'), '2026-12-18');
    expect(parseDateInput('1 feb 2027'), '2027-02-01');
    expect(parseDateInput(''), '');
    expect(parseDateInput('tomorrow'), '');
    expect(parseDateInput('32 Dec 2026'), '');
  });

  test('the round trip holds', () {
    for (final String d in <String>['2026-12-18', '2027-01-01', '2026-03-09']) {
      expect(parseDateInput(prettyDate(d)), d);
    }
  });
}
