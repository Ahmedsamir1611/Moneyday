/// A bill had a due day and nothing else, so it repeated forever. It now has a
/// first period and an end: no end, a number of months, or a month he picks.
///
/// The rules this file pins down: a bill starting next month is not due this
/// one; a twelve-month plan stops after its twelfth and does not fire again; a
/// bill with no end still fires a year later; and none of it touches entries -
/// a bill is a reminder, and the payment is still his to record.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/reminders.dart';

Bill _bill({String start = '', String end = '', int day = 5}) => Bill(
  id: '1',
  name: 'Laptop',
  amount: 250,
  day: day,
  startMonth: start,
  endMonth: end,
);

void main() {
  test('a bill that starts next month is not due this month', () {
    final Bill b = _bill(start: '2027-01');
    expect(b.activeIn('2026-12'), isFalse);
    expect(b.activeIn('2027-01'), isTrue);
    expect(
      b.nextDue('2026-12-10'),
      '2027-01-05',
      reason: 'its first due date is in the month it starts',
    );
  });

  test('a bill that has not started produces no notice', () {
    final List<BillNotice> notices = Reminders.billNotices(<Bill>[
      _bill(start: '2027-02', day: 18),
    ], DateTime(2026, 12, 18, 10));
    expect(notices, isEmpty);
  });

  test('a twelve-month plan ends after its twelfth month', () {
    final Bill b = _bill(start: '2026-01', end: '2026-12');
    expect(b.activeIn('2026-12'), isTrue, reason: 'the twelfth month counts');
    expect(b.activeIn('2027-01'), isFalse);
    expect(b.nextDue('2026-12-01'), '2026-12-05');
    expect(
      b.nextDue('2027-01-01'),
      isEmpty,
      reason: 'nothing is scheduled after the window closes',
    );
    expect(b.endedBy('2027-01-01'), isTrue);
    expect(b.endedBy('2026-12-31'), isFalse);
  });

  test('a bill with no end still fires a year later', () {
    final Bill b = _bill();
    expect(b.activeIn('2027-12'), isTrue);
    expect(b.nextDue('2027-12-01'), '2027-12-05');
    expect(b.endedBy('2030-01-01'), isFalse);
  });

  test('the ends of a bill are kept through a save and a read', () {
    final Bill b = _bill(start: '2026-03', end: '2027-02');
    final Bill back = Bill.fromJson(b.toJson());
    expect(back.startMonth, '2026-03');
    expect(back.endMonth, '2027-02');
  });

  test('a bill made before this existed keeps firing', () {
    final Bill? old = Bill.fromRow(<dynamic>[7, 'Rent', 450000, 1, 0, 0, '']);
    expect(old, isNotNull);
    expect(old!.startMonth, isEmpty);
    expect(old.endMonth, isEmpty);
    expect(old.activeIn('2029-06'), isTrue);
  });

  test('a bill never writes or removes an entry', () {
    // The model carries no entry and no ledger: what it says is when it is due.
    final Bill b = _bill(start: '2026-01', end: '2026-12');
    expect(b.toJson().containsKey('entries'), isFalse);
    expect(b.paidMonths, isEmpty);
  });

  test('a plan can run any number of months, not only the presets', () {
    // 18 months from March 2026 ends in August 2027: the last month it is due.
    String endFrom(String start, int months) {
      final List<String> p = start.split('-');
      int y = int.parse(p.first);
      int m = int.parse(p[1]) + months - 1;
      while (m > 12) {
        m -= 12;
        y += 1;
      }
      return '$y-${m.toString().padLeft(2, '0')}';
    }

    final Bill b = _bill(start: '2026-03', end: endFrom('2026-03', 18));
    expect(b.endMonth, '2027-08');
    expect(
      b.activeIn('2027-08'),
      isTrue,
      reason: 'the eighteenth month counts',
    );
    expect(b.activeIn('2027-09'), isFalse);
    // And the ends of the range still work: ten months, thirty months.
    expect(endFrom('2026-01', 10), '2026-10');
    expect(endFrom('2026-01', 30), '2028-06');
  });
}
